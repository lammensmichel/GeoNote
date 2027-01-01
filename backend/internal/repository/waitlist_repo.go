package repository

import (
	"context"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// WaitlistRepo ecrit la liste d'attente (table beta_signups).
type WaitlistRepo struct {
	pool *pgxpool.Pool
}

func NewWaitlistRepo(pool *pgxpool.Pool) *WaitlistRepo {
	return &WaitlistRepo{pool: pool}
}

// Add inscrit l'adresse. Une adresse deja inscrite n'est pas modifiee :
// personne ne peut changer la ligne d'un autre, et l'appelant ne sait pas
// si l'adresse existait (pas de fuite de la liste).
func (r *WaitlistRepo) Add(ctx context.Context, req model.WaitlistRequest) error {
	_, err := r.pool.Exec(ctx,
		`INSERT INTO beta_signups (email, city, locale, consent_at, consent_version)
		 VALUES ($1, $2, $3, NOW(), $4)
		 ON CONFLICT (email) DO NOTHING`,
		req.Email, req.City, req.Locale, model.WaitlistPrivacyVersion,
	)
	return err
}

// Remove efface la ligne dont l'id est donne (lien de desinscription, #109).
// L'id est un UUID v4 aleatoire, jamais envoye par l'API : seul l'e-mail de
// lancement le contient. Une ligne absente n'est pas une erreur.
func (r *WaitlistRepo) Remove(ctx context.Context, id string) error {
	_, err := r.pool.Exec(ctx, `DELETE FROM beta_signups WHERE id = $1::uuid`, id)
	return err
}

// WaitlistEntry : une ligne de la liste d'attente, pour l'e-mail de lancement.
type WaitlistEntry struct {
	ID     string
	Email  string
	Locale string
}

// ListWaitlist lit toute la liste d'attente (commande cmd/waitlist, jamais
// l'API), dans l'ordre d'inscription.
func ListWaitlist(ctx context.Context, pool *pgxpool.Pool) ([]WaitlistEntry, error) {
	rows, err := pool.Query(ctx,
		`SELECT id::text, email, COALESCE(locale, '') FROM beta_signups ORDER BY created_at, id`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []WaitlistEntry
	for rows.Next() {
		var e WaitlistEntry
		if err := rows.Scan(&e.ID, &e.Email, &e.Locale); err != nil {
			return nil, err
		}
		out = append(out, e)
	}
	return out, rows.Err()
}

// CountWaitlist compte les lignes de la liste d'attente.
func CountWaitlist(ctx context.Context, pool *pgxpool.Pool) (int64, error) {
	var n int64
	err := pool.QueryRow(ctx, `SELECT COUNT(*) FROM beta_signups`).Scan(&n)
	return n, err
}

// PurgeWaitlist efface toute la liste d'attente, apres l'envoi de l'e-mail de
// lancement (promesse de la confidentialite du site, #109).
func PurgeWaitlist(ctx context.Context, pool *pgxpool.Pool) (int64, error) {
	tag, err := pool.Exec(ctx, `DELETE FROM beta_signups`)
	return tag.RowsAffected(), err
}
