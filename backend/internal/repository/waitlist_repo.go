package repository

import (
	"context"
	"time"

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
	ID        string
	Email     string
	Locale    string
	CreatedAt time.Time
}

// ListWaitlist lit toute la liste d'attente (commande cmd/waitlist, jamais
// l'API), dans l'ordre d'inscription.
func ListWaitlist(ctx context.Context, pool *pgxpool.Pool) ([]WaitlistEntry, error) {
	rows, err := pool.Query(ctx,
		`SELECT id::text, email, COALESCE(locale, ''), COALESCE(created_at, 'epoch') FROM beta_signups ORDER BY created_at, id`)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	var out []WaitlistEntry
	for rows.Next() {
		var e WaitlistEntry
		if err := rows.Scan(&e.ID, &e.Email, &e.Locale, &e.CreatedAt); err != nil {
			return nil, err
		}
		out = append(out, e)
	}
	return out, rows.Err()
}

// CountWaitlist compte les lignes de la liste d'attente inscrites au plus tard
// a before (toutes si before est zero).
func CountWaitlist(ctx context.Context, pool *pgxpool.Pool, before time.Time) (int64, error) {
	var n int64
	err := pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM beta_signups WHERE $1::timestamptz IS NULL OR COALESCE(created_at, 'epoch') <= $1`,
		nullTime(before)).Scan(&n)
	return n, err
}

// PurgeWaitlist efface, apres l'envoi de l'e-mail de lancement, les lignes
// inscrites au plus tard a before : celles qui ont recu l'e-mail (promesse de
// la confidentialite du site, #109). Une inscription arrivee apres la
// preparation des liens n'est pas effacee sans avoir recu l'e-mail.
func PurgeWaitlist(ctx context.Context, pool *pgxpool.Pool, before time.Time) (int64, error) {
	tag, err := pool.Exec(ctx, `DELETE FROM beta_signups WHERE COALESCE(created_at, 'epoch') <= $1`, before)
	return tag.RowsAffected(), err
}

func nullTime(t time.Time) any {
	if t.IsZero() {
		return nil
	}
	return t
}
