package repository

import (
	"context"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// maxActiveCampaigns bounds the list read by ListActive. Far above what the
// launch needs (a handful of shops); past it, campaigns ending last are left out.
const maxActiveCampaigns = 500

// ActiveCampaign is a sponsored campaign being shown right now, with its note.
type ActiveCampaign struct {
	ID             string        `json:"id"`
	AdvertiserName string        `json:"advertiser_name"`
	RadiusMeters   int           `json:"radius_meters"`
	EndsAt         time.Time     `json:"ends_at"`
	Message        model.Message `json:"message"`
}

type SponsoredRepo struct {
	pool *pgxpool.Pool
}

func NewSponsoredRepo(pool *pgxpool.Pool) *SponsoredRepo {
	return &SponsoredRepo{pool: pool}
}

// ListActive returns every campaign that may be shown now: status active,
// between its start and end, and whose note anyone may see (public, not
// hidden, not expired, revealed). Only standard notes: a mystery or capsule
// would need masking that a paid placement must not bypass.
// The table holds few rows; the partial index on active campaigns keeps the
// read cheap, and the caller caches the result for a short time.
func (r *SponsoredRepo) ListActive(ctx context.Context) ([]ActiveCampaign, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT c.id, a.name, c.radius_meters, c.ends_at,
		        m.id, m.user_id, u.username, m.content,
		        ST_Y(m.location), ST_X(m.location),
		        m.visibility, m.hashtags, m.likes_count, m.comments_count, m.created_at,
		        m.message_type, m.expires_at, m.mystery_radius, m.scheduled_at, m.unlocks_count
		 FROM sponsored_campaigns c
		 JOIN advertisers a ON a.id = c.advertiser_id
		 JOIN messages m ON m.id = c.message_id
		 JOIN users u ON u.id = m.user_id
		 WHERE c.status = 'active'
		   AND c.starts_at <= NOW() AND c.ends_at > NOW()
		   AND m.visibility = 'public'
		   AND NOT m.is_hidden
		   AND m.message_type = 'standard'
		   AND (m.expires_at IS NULL OR m.expires_at > NOW())
		   AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())
		 ORDER BY c.ends_at
		 LIMIT $1`, maxActiveCampaigns)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var out []ActiveCampaign
	for rows.Next() {
		var c ActiveCampaign
		m := &c.Message
		if err := rows.Scan(
			&c.ID, &c.AdvertiserName, &c.RadiusMeters, &c.EndsAt,
			&m.ID, &m.UserID, &m.Username, &m.Content,
			&m.Latitude, &m.Longitude, &m.Visibility, &m.Hashtags,
			&m.LikesCount, &m.CommentsCount, &m.CreatedAt,
			&m.MessageType, &m.ExpiresAt, &m.MysteryRadius, &m.ScheduledAt, &m.UnlocksCount,
		); err != nil {
			return nil, err
		}
		out = append(out, c)
	}
	return out, rows.Err()
}
