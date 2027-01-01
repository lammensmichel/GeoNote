package repository

import (
	"context"
	"errors"
	"regexp"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/model"
)

var hashtagRe = regexp.MustCompile(`#([a-zA-Z0-9_]+)`)

type MessageRepo struct {
	pool *pgxpool.Pool
}

// SQL expressions for the two columns added by migration 014, with m =
// messages and u = users. The teaser is only sent for mystery messages.
const (
	teaserColumn   = `COALESCE(CASE WHEN m.message_type = 'mystery' THEN m.teaser END, '')`
	officialColumn = `(u.role = 'official')`
)

func NewMessageRepo(pool *pgxpool.Pool) *MessageRepo {
	return &MessageRepo{pool: pool}
}

func (r *MessageRepo) Create(ctx context.Context, userID string, req model.CreateMessageRequest) (*model.Message, error) {
	hashtags := extractHashtags(req.Content)
	vis := req.Visibility
	if vis == "" {
		vis = "public"
	}
	msgType := req.MessageType
	if msgType == "" {
		msgType = "standard"
	}
	mysteryRadius := req.MysteryRadius
	if mysteryRadius <= 0 {
		mysteryRadius = 50
	}

	// Compute expiry
	var expiresAt *time.Time
	switch msgType {
	case "standard":
		t := time.Now().Add(24 * time.Hour)
		expiresAt = &t
	case "capsule":
		// Capsule expires 24h after scheduled reveal
		if scheduled, err := time.Parse(time.RFC3339, req.ScheduledAt); err == nil {
			t := scheduled.Add(24 * time.Hour)
			expiresAt = &t
		}
	}
	// Mystery messages don't auto-expire

	var scheduledAt *time.Time
	if msgType == "capsule" && req.ScheduledAt != "" {
		if t, err := time.Parse(time.RFC3339, req.ScheduledAt); err == nil {
			scheduledAt = &t
		}
	}

	msg := &model.Message{}
	err := r.pool.QueryRow(ctx,
		`WITH ins AS (
		   INSERT INTO messages (user_id, content, location, visibility, hashtags,
		                         message_type, expires_at, mystery_radius, scheduled_at)
		   SELECT $1, $2, ST_SetSRID(ST_MakePoint($4, $3), 4326), $5, $6, $7, $8, $9, $10
		   FROM users WHERE id = $1 AND banned_at IS NULL
		   FOR SHARE -- waits for a ban in progress (BanAuthor), then sees it (#89)
		   RETURNING *
		 )
		 SELECT ins.id, ins.user_id, u.username, ins.content,
		        ST_Y(ins.location) AS latitude, ST_X(ins.location) AS longitude,
		        ins.visibility, ins.hashtags, ins.likes_count, ins.comments_count, ins.created_at,
		        ins.message_type, ins.expires_at, ins.mystery_radius, ins.scheduled_at, ins.unlocks_count,
		        `+officialColumn+`
		 FROM ins JOIN users u ON ins.user_id = u.id`,
		userID, strings.TrimSpace(req.Content), req.Latitude, req.Longitude, vis, hashtags,
		msgType, expiresAt, mysteryRadius, scheduledAt,
	).Scan(
		&msg.ID, &msg.UserID, &msg.Username, &msg.Content, &msg.Latitude, &msg.Longitude,
		&msg.Visibility, &msg.Hashtags, &msg.LikesCount, &msg.CommentsCount, &msg.CreatedAt,
		&msg.MessageType, &msg.ExpiresAt, &msg.MysteryRadius, &msg.ScheduledAt, &msg.UnlocksCount,
		&msg.AuthorOfficial,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrBanned // banned (RequireRules checked it before, without a lock)
	}
	if err != nil {
		return nil, err
	}
	return msg, nil
}

func (r *MessageRepo) GetNearby(ctx context.Context, q model.NearbyQuery) ([]model.Message, error) {
	// Notes of people the viewer blocked (or who blocked the viewer) are
	// dropped here, after the SQL function: the map may then show a few less
	// than q.Limit notes, which is fine and keeps get_nearby_messages unchanged.
	rows, err := r.pool.Query(ctx,
		// The SQL function keeps its columns (no migration needed); the
		// teaser and the author role come from two primary-key joins on at
		// most `limit` rows.
		`SELECT n.id, n.user_id, n.username, n.content, n.latitude, n.longitude,
		        n.visibility, n.hashtags, n.likes_count, n.comments_count, n.created_at, n.distance_meters,
		        n.message_type, n.expires_at, n.mystery_radius, n.scheduled_at, n.unlocks_count,
		        `+teaserColumn+`, `+officialColumn+`
		 FROM get_nearby_messages($1, $2, $3, $4, $5) n
		 JOIN messages m ON m.id = n.id
		 JOIN users u ON u.id = n.user_id
		 WHERE NOT `+blockedBetween("$5::uuid", "n.user_id")+`
		 ORDER BY n.distance_meters`,
		q.Latitude, q.Longitude, q.Radius, q.Limit, nullableUUID(q.UserID),
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var messages []model.Message
	for rows.Next() {
		var m model.Message
		var dist float64
		if err := rows.Scan(
			&m.ID, &m.UserID, &m.Username, &m.Content,
			&m.Latitude, &m.Longitude, &m.Visibility, &m.Hashtags,
			&m.LikesCount, &m.CommentsCount, &m.CreatedAt, &dist,
			&m.MessageType, &m.ExpiresAt, &m.MysteryRadius, &m.ScheduledAt, &m.UnlocksCount,
			&m.Teaser, &m.AuthorOfficial,
		); err != nil {
			return nil, err
		}
		m.Distance = &dist
		messages = append(messages, m)
	}

	if q.Hashtag != "" {
		tag := strings.ToLower(strings.TrimPrefix(q.Hashtag, "#"))
		filtered := messages[:0]
		for _, m := range messages {
			for _, h := range m.Hashtags {
				if strings.Contains(strings.ToLower(h), tag) {
					filtered = append(filtered, m)
					break
				}
			}
		}
		messages = filtered
	}

	return messages, nil
}

// MessagePlace decrit ou se trouvait un message supprime ou masque, pour
// prevenir les appareils proches.
type MessagePlace struct {
	Latitude, Longitude float64
	Visibility          string
	ScheduledAt         *time.Time
}

func (r *MessageRepo) Delete(ctx context.Context, id, userID string) (*MessagePlace, error) {
	var d MessagePlace
	err := r.pool.QueryRow(ctx,
		`DELETE FROM messages WHERE id = $1 AND user_id = $2
		 RETURNING ST_Y(location), ST_X(location), visibility, scheduled_at`, id, userID,
	).Scan(&d.Latitude, &d.Longitude, &d.Visibility, &d.ScheduledAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	return &d, nil
}

// GetByUser lists the messages of userID as seen by viewerID ("" = not
// signed in). With publicOnly (anyone but the author), only what the map
// would show to everyone is returned: public, not hidden by moderation, not
// expired, capsule already revealed. Nothing is returned when the viewer and
// the author blocked each other.
func (r *MessageRepo) GetByUser(ctx context.Context, userID, viewerID string, publicOnly bool) ([]model.Message, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT m.id, m.user_id, u.username, m.content,
		        ST_Y(m.location) AS latitude, ST_X(m.location) AS longitude,
		        m.visibility, m.hashtags, m.likes_count, m.comments_count, m.created_at,
		        m.message_type, m.expires_at, m.mystery_radius, m.scheduled_at, m.unlocks_count,
		        `+teaserColumn+`, `+officialColumn+`
		 FROM messages m
		 JOIN users u ON m.user_id = u.id
		 WHERE m.user_id = $1
		   AND (NOT $2::boolean OR (
		        m.visibility = 'public'
		    AND NOT m.is_hidden
		    AND (m.expires_at IS NULL OR m.expires_at > NOW())
		    AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())))
		   AND NOT `+blockedBetween("$3::uuid", "m.user_id")+`
		 ORDER BY m.created_at DESC`,
		userID, publicOnly, nullableUUID(viewerID),
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var messages []model.Message
	for rows.Next() {
		var m model.Message
		if err := rows.Scan(
			&m.ID, &m.UserID, &m.Username, &m.Content,
			&m.Latitude, &m.Longitude, &m.Visibility, &m.Hashtags,
			&m.LikesCount, &m.CommentsCount, &m.CreatedAt,
			&m.MessageType, &m.ExpiresAt, &m.MysteryRadius, &m.ScheduledAt, &m.UnlocksCount,
			&m.Teaser, &m.AuthorOfficial,
		); err != nil {
			return nil, err
		}
		messages = append(messages, m)
	}
	return messages, nil
}

// UnlockMystery records that a user unlocked a mystery message. Returns true if newly unlocked.
func (r *MessageRepo) UnlockMystery(ctx context.Context, messageID, userID string) (bool, error) {
	result, err := r.pool.Exec(ctx,
		`INSERT INTO message_unlocks (message_id, user_id) VALUES ($1, $2) ON CONFLICT DO NOTHING`,
		messageID, userID)
	if err != nil {
		return false, err
	}
	return result.RowsAffected() > 0, nil
}

// IsUnlocked checks if a user has unlocked a mystery message.
func (r *MessageRepo) IsUnlocked(ctx context.Context, messageID, userID string) (bool, error) {
	var exists bool
	err := r.pool.QueryRow(ctx,
		`SELECT EXISTS(SELECT 1 FROM message_unlocks WHERE message_id = $1 AND user_id = $2)`,
		messageID, userID).Scan(&exists)
	return exists, err
}

// GetHeatmap returns aggregated activity points.
func (r *MessageRepo) GetHeatmap(ctx context.Context, lat, lng float64, radius int) ([]model.HeatmapPoint, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT grid_lat, grid_lng, intensity FROM get_heatmap($1, $2, $3)`,
		lat, lng, radius)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var points []model.HeatmapPoint
	for rows.Next() {
		var p model.HeatmapPoint
		if err := rows.Scan(&p.Lat, &p.Lng, &p.Intensity); err != nil {
			return nil, err
		}
		points = append(points, p)
	}
	return points, nil
}

// GetLeaderboard returns local rankings.
func (r *MessageRepo) GetLeaderboard(ctx context.Context, lat, lng float64, radius, limit int) ([]model.LeaderboardEntry, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT user_id, username, total_posts, total_likes, score FROM get_leaderboard($1, $2, $3, $4)`,
		lat, lng, radius, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var entries []model.LeaderboardEntry
	for rows.Next() {
		var e model.LeaderboardEntry
		if err := rows.Scan(&e.UserID, &e.Username, &e.TotalPosts, &e.TotalLikes, &e.Score); err != nil {
			return nil, err
		}
		entries = append(entries, e)
	}
	return entries, nil
}

// DetectEvents finds clusters of recent messages indicating live events.
func (r *MessageRepo) DetectEvents(ctx context.Context, lat, lng float64, radius int) ([]model.Event, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT grid_lat, grid_lng, message_count, user_count, first_message_at, last_message_at, top_hashtags
		 FROM detect_events($1, $2, $3)`,
		lat, lng, radius)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var events []model.Event
	for rows.Next() {
		var e model.Event
		if err := rows.Scan(&e.GridLat, &e.GridLng, &e.MessageCount, &e.UserCount,
			&e.FirstMessageAt, &e.LastMessageAt, &e.TopHashtags); err != nil {
			return nil, err
		}
		events = append(events, e)
	}
	return events, nil
}

// GetMessageContent fetches only the content field for a message.
func (r *MessageRepo) GetMessageContent(ctx context.Context, messageID string) (string, error) {
	var content string
	err := r.pool.QueryRow(ctx, `SELECT content FROM messages WHERE id = $1`, messageID).Scan(&content)
	return content, err
}

// SearchByHashtag finds messages containing the given hashtag, with pagination.
func (r *MessageRepo) SearchByHashtag(ctx context.Context, hashtag string, limit, offset int) ([]model.Message, int, error) {
	tag := strings.ToLower(strings.TrimPrefix(hashtag, "#"))

	// Get total count
	var total int
	err := r.pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM messages
		 WHERE $1 = ANY(hashtags)
		   AND visibility = 'public' AND NOT is_hidden
		   AND message_type <> 'mystery'
		   AND (expires_at IS NULL OR expires_at > NOW())
		   AND (scheduled_at IS NULL OR scheduled_at <= NOW())`,
		tag,
	).Scan(&total)
	if err != nil {
		return nil, 0, err
	}

	// Get paginated results
	rows, err := r.pool.Query(ctx,
		`SELECT m.id, m.user_id, u.username, m.content,
		        ST_Y(m.location) AS latitude, ST_X(m.location) AS longitude,
		        m.visibility, m.hashtags, m.likes_count, m.comments_count, m.created_at,
		        m.message_type, m.expires_at, m.mystery_radius, m.scheduled_at, m.unlocks_count,
		        `+teaserColumn+`, `+officialColumn+`
		 FROM messages m
		 JOIN users u ON m.user_id = u.id
		 WHERE $1 = ANY(m.hashtags)
		   AND m.visibility = 'public' AND NOT m.is_hidden
		   AND m.message_type <> 'mystery'
		   AND (m.expires_at IS NULL OR m.expires_at > NOW())
		   AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())
		 ORDER BY m.created_at DESC
		 LIMIT $2 OFFSET $3`,
		tag, limit, offset,
	)
	if err != nil {
		return nil, 0, err
	}
	defer rows.Close()

	var messages []model.Message
	for rows.Next() {
		var m model.Message
		if err := rows.Scan(
			&m.ID, &m.UserID, &m.Username, &m.Content,
			&m.Latitude, &m.Longitude, &m.Visibility, &m.Hashtags,
			&m.LikesCount, &m.CommentsCount, &m.CreatedAt,
			&m.MessageType, &m.ExpiresAt, &m.MysteryRadius, &m.ScheduledAt, &m.UnlocksCount,
			&m.Teaser, &m.AuthorOfficial,
		); err != nil {
			return nil, 0, err
		}
		messages = append(messages, m)
	}
	return messages, total, nil
}

// GetPopularHashtags returns the most used hashtags across recent messages.
func (r *MessageRepo) GetPopularHashtags(ctx context.Context, limit int) ([]model.HashtagResult, error) {
	rows, err := r.pool.Query(ctx,
		`SELECT tag, COUNT(*) AS cnt
		 FROM messages, unnest(hashtags) AS tag
		 WHERE visibility = 'public' AND NOT is_hidden
		   AND message_type <> 'mystery'
		   AND (expires_at IS NULL OR expires_at > NOW())
		   AND (scheduled_at IS NULL OR scheduled_at <= NOW())
		 GROUP BY tag
		 ORDER BY cnt DESC
		 LIMIT $1`,
		limit,
	)
	if err != nil {
		return nil, err
	}
	defer rows.Close()

	var results []model.HashtagResult
	for rows.Next() {
		var h model.HashtagResult
		if err := rows.Scan(&h.Tag, &h.Count); err != nil {
			return nil, err
		}
		results = append(results, h)
	}
	return results, nil
}

func extractHashtags(content string) []string {
	matches := hashtagRe.FindAllStringSubmatch(content, -1)
	seen := make(map[string]bool)
	var tags []string
	for _, m := range matches {
		tag := strings.ToLower(m[1])
		if !seen[tag] {
			seen[tag] = true
			tags = append(tags, tag)
		}
	}
	return tags
}
