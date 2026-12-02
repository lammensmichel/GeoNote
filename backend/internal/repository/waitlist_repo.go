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
