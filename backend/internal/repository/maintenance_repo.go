package repository

import (
	"context"
	"errors"
	"fmt"
	"net"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// PurgeRunName is the maintenance_runs row of the daily erasure of expired
// messages (migration 017, ticket #4).
const PurgeRunName = "purge_expired"

// maintenanceLockKey : cle du verrou consultatif des taches de maintenance
// (differente de celle des migrations, internal/dbmigrate).
const maintenanceLockKey int64 = 7_202_612_280_004

// retryAfterFailure : un passage en echec est retente environ une heure
// plus tard, pas 24 h.
const retryAfterFailure = time.Hour

// claimRunSQL reserve le passage s'il est du : aucune ligne, ou un dernier
// passage commence il y a plus de $2 secondes. Rien n'est renvoye sinon.
const claimRunSQL = `
INSERT INTO maintenance_runs (name, started_at) VALUES ($1, NOW())
ON CONFLICT (name) DO UPDATE SET started_at = NOW()
WHERE maintenance_runs.started_at < NOW() - make_interval(secs => $2)
RETURNING true`

// ClaimRun reserve, pour une seule instance a la fois, le passage `name`
// s'il n'a pas commence depuis `every`. Une transaction courte : verrou
// consultatif de transaction (compatible avec le pooler de Neon), puis une
// seule ecriture. false = pas du, ou une autre instance tient le verrou.
func ClaimRun(ctx context.Context, pool *pgxpool.Pool, name string, every time.Duration) (bool, error) {
	tx, err := pool.Begin(ctx)
	if err != nil {
		return false, err
	}
	defer tx.Rollback(ctx) //nolint:errcheck // sans effet apres Commit

	var locked bool
	if err := tx.QueryRow(ctx, `SELECT pg_try_advisory_xact_lock($1)`, maintenanceLockKey).Scan(&locked); err != nil {
		return false, err
	}
	if !locked {
		return false, nil
	}
	var claimed bool
	err = tx.QueryRow(ctx, claimRunSQL, name, every.Seconds()).Scan(&claimed)
	if errors.Is(err, pgx.ErrNoRows) {
		return false, tx.Commit(ctx)
	}
	if err != nil {
		return false, err
	}
	return claimed, tx.Commit(ctx)
}

// FinishRun note la fin du passage : nombre de messages effaces et, en cas
// d'echec, un code court (jamais un texte d'erreur). Un echec avance
// started_at pour que le passage soit retente apres retryAfterFailure.
func FinishRun(ctx context.Context, pool *pgxpool.Pool, name string, every time.Duration, count int64, errCode string) error {
	_, err := pool.Exec(ctx, `
UPDATE maintenance_runs SET
    finished_at = NOW(),
    last_count  = $2,
    last_error  = NULLIF($3, ''),
    started_at  = CASE WHEN $3 = '' THEN started_at
                       ELSE NOW() - make_interval(secs => $4) END
WHERE name = $1`, name, count, errCode, (every - retryAfterFailure).Seconds())
	return err
}

// LastRun lit la trace du dernier passage (tests, verification).
func LastRun(ctx context.Context, pool *pgxpool.Pool, name string) (started time.Time, finished *time.Time, count int64, errCode *string, err error) {
	err = pool.QueryRow(ctx, `SELECT started_at, finished_at, last_count, last_error FROM maintenance_runs WHERE name = $1`, name).
		Scan(&started, &finished, &count, &errCode)
	return
}

// ErrorCode resume une erreur en un code court qui peut apparaitre dans un
// journal public ou en base : SQLSTATE d'une erreur PostgreSQL, sinon une
// categorie. Jamais le texte de l'erreur (il peut citer des donnees ou
// nommer le serveur).
func ErrorCode(err error) string {
	var pgErr *pgconn.PgError
	var connErr *pgconn.ConnectError
	var netErr net.Error
	switch {
	case err == nil:
		return ""
	case errors.As(err, &pgErr):
		return pgErr.Code
	case errors.Is(err, context.DeadlineExceeded) || pgconn.Timeout(err):
		return "timeout"
	case errors.Is(err, context.Canceled):
		return "canceled"
	case errors.As(err, &connErr):
		return "connect"
	case errors.As(err, &netErr):
		return "network"
	}
	return "other"
}

// PublicError traduit ErrorCode en une phrase pour un journal public.
func PublicError(err error) error {
	switch code := ErrorCode(err); code {
	case "":
		return nil
	case "timeout":
		return errors.New("delai depasse")
	case "canceled":
		return errors.New("passage interrompu")
	case "connect":
		return errors.New("connexion a la base impossible")
	case "network":
		return errors.New("connexion a la base perdue")
	case "other":
		return errors.New("erreur inattendue")
	default:
		return fmt.Errorf("erreur de la base (SQLSTATE %s)", code)
	}
}
