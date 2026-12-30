package repository

import (
	"context"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// StatsRepo lit les compteurs internes (GET /api/v1/admin/stats, #34).
type StatsRepo struct {
	db rowQuerier
}

// rowQuerier : le pool, ou une transaction dans les tests.
type rowQuerier interface {
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
}

func NewStatsRepo(pool *pgxpool.Pool) *StatsRepo {
	return &StatsRepo{db: pool}
}

// adminStatsSQL : une seule requete, uniquement des COUNT. Les tables sont
// petites (retention de 30 jours sur les notes) ; les filtres sur 7 jours
// utilisent idx_messages_created_at. Pas de cache : appel manuel, rare.
const adminStatsSQL = `
WITH official AS (
    SELECT id FROM users WHERE role = 'official'
), recent AS (
    SELECT user_id FROM messages        WHERE created_at > NOW() - INTERVAL '7 days'
    UNION
    SELECT user_id FROM interactions    WHERE created_at > NOW() - INTERVAL '7 days'
    UNION
    SELECT user_id FROM reactions       WHERE created_at > NOW() - INTERVAL '7 days'
    UNION
    SELECT user_id FROM message_unlocks WHERE unlocked_at > NOW() - INTERVAL '7 days'
)
SELECT
    (SELECT COUNT(*) FROM users WHERE role <> 'official'),
    (SELECT COUNT(*) FROM recent WHERE user_id NOT IN (SELECT id FROM official)),
    (SELECT COUNT(*) FROM messages
      WHERE user_id NOT IN (SELECT id FROM official)
        AND NOT is_hidden
        AND (expires_at IS NULL OR expires_at > NOW())
        AND (scheduled_at IS NULL OR scheduled_at <= NOW())),
    (SELECT COUNT(*) FROM messages
      WHERE user_id NOT IN (SELECT id FROM official)
        AND NOT is_hidden
        AND created_at > NOW() - INTERVAL '7 days'),
    (SELECT COUNT(*) FROM messages WHERE user_id IN (SELECT id FROM official)),
    (SELECT COUNT(*) FROM beta_signups)`

// AdminStats renvoie les compteurs (aucune ligne, aucune donnee personnelle).
func (r *StatsRepo) AdminStats(ctx context.Context) (model.AdminStats, error) {
	var s model.AdminStats
	err := r.db.QueryRow(ctx, adminStatsSQL).Scan(
		&s.Inscrits, &s.Actifs7j, &s.MessagesVisibles, &s.Messages7j,
		&s.MessagesOfficiels, &s.ListeAttente,
	)
	return s, err
}
