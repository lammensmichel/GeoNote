// Package dbmigrate applique au demarrage de l'API les migrations SQL qui
// manquent, comme scripts/migrate.sh --additive-only --hide-url : voie de
// secours quand le workflow « Migrate production » ne peut pas tourner
// (ticket #72, docs/migrations.md).
//
// Regles :
//   - meme table schema_migrations que scripts/migrate.sh ;
//   - seulement des migrations additives (CheckAdditive = check-additive.sh) :
//     une seule refusee et rien n'est applique ;
//   - jamais les donnees de test (NNN_seed_data) ;
//   - base qui a des tables mais aucune migration enregistree : rien
//     (il faut d'abord un --baseline a la main) ;
//   - chaque migration dans sa transaction, sous un verrou Postgres
//     (pg_try_advisory_xact_lock, aussi pris par scripts/migrate.sh) :
//     plusieurs instances qui demarrent ensemble n'appliquent rien deux
//     fois, et celle qui ne l'a pas n'attend pas. Le verrou est lie a la
//     transaction, donc il marche aussi derriere un pooler (PgBouncer en
//     mode transaction) ; la connexion utilisee est ensuite fermee ;
//   - le journal ne cite ni l'URL de la base ni le texte d'une erreur SQL
//     (il peut contenir des donnees) : seulement le fichier et le SQLSTATE.
//
// Un echec n'arrete jamais l'API : Run renvoie une erreur que main journalise.
package dbmigrate

import (
	"bytes"
	"context"
	"errors"
	"fmt"
	"io/fs"
	"regexp"
	"sort"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

// lockKey : cle du verrou consultatif reservee a ces migrations (valeur
// arbitraire ; aucun autre code de GeoNote n'en prend).
const lockKey int64 = 7_202_612_110_072

// Result : ce que Run a fait.
type Result struct {
	Applied []string            // appliquees par cet appel, dans l'ordre
	Refused map[string][]string // migrations non additives -> raisons
	// Busy : une autre instance appliquait deja ; celle-ci n'attend pas,
	// la suite se fera a son prochain demarrage si besoin.
	Busy bool
}

// Erreurs renvoyees par Run (rien n'est applique dans les trois cas).
var (
	ErrNotAdditive   = errors.New("migration(s) non additive(s) : a appliquer par Michel, a la main (docs/migrations.md)")
	ErrNeedsBaseline = errors.New("la base a deja des tables mais aucune migration enregistree : faire d'abord scripts/migrate.sh --baseline=NNN (docs/migrations.md)")
	ErrBadFile       = errors.New("fichier de migration invalide")
)

// LockTimeout : attente maximale d'un verrou de table par une migration
// (comme migrate.sh) ; plutot echouer que bloquer l'API.
var LockTimeout = 10 * time.Second

var (
	validName = regexp.MustCompile(`^[0-9]{3}_[a-z0-9_]+$`)
	seedName  = regexp.MustCompile(`^[0-9]{3}_seed_data$`)
	// Meme refus que migrate.sh : la transaction est geree ici.
	txStatement = regexp.MustCompile(`(?im)^[\t\v\f\r ]*(BEGIN|COMMIT|ROLLBACK|START[\t\v\f\r ]+TRANSACTION)[\t\v\f\r ]*;|CONCURRENTLY`)
)

type file struct {
	version string
	sql     []byte
}

// load lit les NNN_sujet.up.sql de fsys, tries par nom, sans les donnees
// de test.
func load(fsys fs.FS) ([]file, error) {
	names, err := fs.Glob(fsys, "*.up.sql")
	if err != nil {
		return nil, err
	}
	sort.Strings(names)
	var files []file
	for _, name := range names {
		v := strings.TrimSuffix(name, ".up.sql")
		if !validName.MatchString(v) {
			return nil, fmt.Errorf("%w : %s (attendu : 008_mon_sujet.up.sql)", ErrBadFile, name)
		}
		b, err := fs.ReadFile(fsys, name)
		if err != nil {
			return nil, err
		}
		if txStatement.Match(b) {
			return nil, fmt.Errorf("%w : %s contient BEGIN/COMMIT ou CONCURRENTLY", ErrBadFile, name)
		}
		if seedName.MatchString(v) {
			continue
		}
		files = append(files, file{version: v, sql: b})
	}
	return files, nil
}

// state : versions enregistrees et presence de la table users.
type state struct {
	hasTable bool
	hasUsers bool
	applied  map[string]bool
}

type querier interface {
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
}

func readState(ctx context.Context, q querier) (state, error) {
	s := state{applied: map[string]bool{}}
	if err := q.QueryRow(ctx, `SELECT to_regclass('public.schema_migrations') IS NOT NULL,
		to_regclass('public.users') IS NOT NULL`).Scan(&s.hasTable, &s.hasUsers); err != nil {
		return s, err
	}
	if !s.hasTable {
		return s, nil
	}
	rows, err := q.Query(ctx, `SELECT version FROM schema_migrations`)
	if err != nil {
		return s, err
	}
	versions, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		return s, err
	}
	for _, v := range versions {
		s.applied[v] = true
	}
	return s, nil
}

// pending : migrations a faire, ou une erreur si rien ne doit etre applique.
func pending(files []file, s state) ([]file, map[string][]string, error) {
	if len(s.applied) == 0 && s.hasUsers {
		return nil, nil, ErrNeedsBaseline
	}
	var todo []file
	refused := map[string][]string{}
	for _, f := range files {
		if s.applied[f.version] {
			continue
		}
		todo = append(todo, f)
		if r := CheckAdditive(f.sql); len(r) > 0 {
			refused[f.version] = r
		}
	}
	if len(refused) > 0 {
		return nil, refused, ErrNotAdditive
	}
	return todo, nil, nil
}

// Run applique les migrations additives de fsys qui manquent. logf recoit
// une ligne par migration appliquee ou refusee (jamais l'URL ni de donnee).
func Run(ctx context.Context, pool *pgxpool.Pool, fsys fs.FS, logf func(format string, args ...any)) (Result, error) {
	var res Result
	files, err := load(fsys)
	if err != nil {
		return res, err
	}

	// Chemin rapide, sans verrou : base a jour = une seule lecture.
	s, err := readState(ctx, pool)
	if err != nil {
		return res, safeErr("lecture de schema_migrations", err)
	}
	todo, refused, err := pending(files, s)
	if err != nil {
		res.Refused = refused
		logRefused(logf, refused)
		return res, err
	}
	if len(todo) == 0 {
		return res, nil
	}

	// Une transaction par migration ; tout est relu sous le verrou, car une
	// autre instance a pu avancer entre-temps.
	for range todo {
		step, err := applyNext(ctx, pool, files)
		if err != nil {
			res.Refused = step.refused
			logRefused(logf, step.refused)
			return res, err
		}
		if step.busy {
			res.Busy = true
			logf("[migrations] une autre instance applique les migrations : rien a faire ici")
			break
		}
		if step.version == "" {
			break
		}
		res.Applied = append(res.Applied, step.version)
		logf("[migrations] appliquee : %s", step.version)
	}
	return res, nil
}

type stepResult struct {
	version string              // appliquee, "" si plus rien a faire
	busy    bool                // verrou pris par une autre instance
	refused map[string][]string // raisons d'un refus vu sous le verrou
}

var bom = []byte("\xEF\xBB\xBF")

// applyNext applique la premiere migration qui manque, sous le verrou.
// Sans attente : si une autre instance tient le verrou, elle s'en charge et
// celle-ci demarre tout de suite (pas de demarrage bloque derriere elle).
func applyNext(ctx context.Context, pool *pgxpool.Pool, files []file) (stepResult, error) {
	var r stepResult
	c, err := pool.Acquire(ctx)
	if err != nil {
		return r, safeErr("connexion", err)
	}
	// Une migration peut changer sa session (SET, table temporaire...) :
	// cette connexion n'est pas rendue au pool, elle est fermee.
	defer func() {
		conn := c.Hijack()
		closeCtx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
		defer cancel()
		_ = conn.Close(closeCtx)
	}()

	tx, err := c.Begin(ctx)
	if err != nil {
		return r, safeErr("ouverture de transaction", err)
	}
	defer tx.Rollback(ctx) //nolint:errcheck // sans effet apres Commit

	var locked bool
	if err := tx.QueryRow(ctx, `SELECT pg_try_advisory_xact_lock($1)`, lockKey).Scan(&locked); err != nil {
		return r, safeErr("verrou", err)
	}
	if !locked {
		r.busy = true
		return r, nil
	}
	s, err := readState(ctx, tx)
	if err != nil {
		return r, safeErr("lecture de schema_migrations", err)
	}
	todo, refused, err := pending(files, s)
	if err != nil {
		r.refused = refused
		return r, err
	}
	if len(todo) == 0 {
		return r, nil
	}
	f := todo[0]

	if !s.hasTable {
		if _, err := tx.Exec(ctx, `CREATE TABLE IF NOT EXISTS schema_migrations (
			version TEXT PRIMARY KEY,
			applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
		)`); err != nil {
			return r, safeErr("creation de schema_migrations", err)
		}
	}
	// lock_timeout ne limite que les verrous de tables pris par la migration.
	if _, err := tx.Exec(ctx, fmt.Sprintf(`SET LOCAL lock_timeout = '%dms'`, LockTimeout.Milliseconds())); err != nil {
		return r, safeErr("lock_timeout", err)
	}
	if _, err := tx.Exec(ctx, `SET LOCAL client_min_messages = warning`); err != nil {
		return r, safeErr("client_min_messages", err)
	}
	// Sans argument : protocole simple, plusieurs instructions permises.
	// psql ignore un BOM en tete de fichier, PostgreSQL non.
	if _, err := tx.Exec(ctx, string(bytes.TrimPrefix(f.sql, bom))); err != nil {
		return r, safeErr(f.version+" a echoue, rien n'est garde de cette migration", err)
	}
	if _, err := tx.Exec(ctx, `INSERT INTO schema_migrations (version) VALUES ($1)`, f.version); err != nil {
		return r, safeErr("enregistrement de "+f.version, err)
	}
	// Derriere un pooler (mode transaction), la session serveur sert a
	// d'autres : on efface ce que la migration aurait pu y laisser.
	if _, err := tx.Exec(ctx, `RESET ALL; SELECT pg_advisory_unlock_all(); DISCARD TEMP`); err != nil {
		return r, safeErr("remise a zero de la session", err)
	}
	if err := tx.Commit(ctx); err != nil {
		return r, safeErr("validation de "+f.version, err)
	}
	r.version = f.version
	return r, nil
}

func logRefused(logf func(string, ...any), refused map[string][]string) {
	versions := make([]string, 0, len(refused))
	for v := range refused {
		versions = append(versions, v)
	}
	sort.Strings(versions)
	for _, v := range versions {
		logf("[migrations] refusee : %s : %s", v, strings.Join(refused[v], ", "))
	}
}

// safeErr ne garde d'une erreur Postgres que son code SQLSTATE : le message
// peut citer des donnees, une erreur de connexion l'hote ou l'utilisateur.
func safeErr(step string, err error) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) {
		return fmt.Errorf("%s (SQLSTATE %s)", step, pgErr.Code)
	}
	if errors.Is(err, context.DeadlineExceeded) || errors.Is(err, context.Canceled) {
		return fmt.Errorf("%s : delai depasse", step)
	}
	return fmt.Errorf("%s : erreur (detail masque : il peut citer la base)", step)
}
