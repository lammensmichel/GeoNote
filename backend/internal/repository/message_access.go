package repository

import (
	"context"
	"errors"

	"github.com/jackc/pgx/v5"
	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// CanSeeMessage reports whether viewerID ("" = not signed in) may see the
// message, and so read or post its comments, likes and reactions (#53).
// The author sees all their messages; anyone else only what the map shows
// to everyone: public, not hidden by moderation, not expired, capsule
// already revealed. An unknown or malformed id gives false, never an error.
func (r *InteractionRepo) CanSeeMessage(ctx context.Context, messageID, viewerID string) (bool, error) {
	if !looksLikeUUID(messageID) {
		return false, nil
	}
	var viewer any
	if looksLikeUUID(viewerID) {
		viewer = viewerID
	}
	var ok bool
	err := r.pool.QueryRow(ctx,
		`SELECT EXISTS (
		   SELECT 1 FROM messages m
		   WHERE m.id = $1::uuid
		     AND (m.user_id = $2::uuid
		          OR (m.visibility = 'public'
		              AND NOT m.is_hidden
		              AND (m.expires_at IS NULL OR m.expires_at > NOW())
		              AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW()))))`,
		messageID, viewer,
	).Scan(&ok)
	return ok, err
}

// looksLikeUUID reports whether s has the canonical UUID form
// (8-4-4-4-12 hex digits), so PostgreSQL will accept it.
func looksLikeUUID(s string) bool {
	if len(s) != 36 {
		return false
	}
	for i := 0; i < len(s); i++ {
		c := s[i]
		switch i {
		case 8, 13, 18, 23:
			if c != '-' {
				return false
			}
		default:
			if !('0' <= c && c <= '9' || 'a' <= c && c <= 'f' || 'A' <= c && c <= 'F') {
				return false
			}
		}
	}
	return true
}

// GetVisible returns one message as viewerID ("" = not signed in) may see it,
// with the same rule as CanSeeMessage (#66, shared links). Unlocked tells
// whether viewerID has opened it (mystery). A message the viewer may not see,
// a note whose author and viewer blocked each other (#5), an unknown or
// malformed id all give ErrNotFound, so the caller cannot tell them apart.
// Content is NOT masked here: the service does it.
func (r *MessageRepo) GetVisible(ctx context.Context, messageID, viewerID string) (m *model.Message, unlocked bool, err error) {
	if !looksLikeUUID(messageID) {
		return nil, false, ErrNotFound
	}
	var viewer any
	if looksLikeUUID(viewerID) {
		viewer = viewerID
	}
	var msg model.Message
	err = r.pool.QueryRow(ctx,
		`SELECT m.id, m.user_id, u.username, m.content,
		        ST_Y(m.location), ST_X(m.location),
		        m.visibility, m.hashtags, m.likes_count, m.comments_count, m.created_at,
		        m.message_type, m.expires_at, m.mystery_radius, m.scheduled_at, m.unlocks_count,
		        ($2::uuid IS NOT NULL AND EXISTS (
		          SELECT 1 FROM message_unlocks mu
		          WHERE mu.message_id = m.id AND mu.user_id = $2::uuid)),
		        `+teaserColumn+`, `+officialColumn+`
		 FROM messages m
		 JOIN users u ON u.id = m.user_id
		 WHERE m.id = $1::uuid
		   AND (m.user_id = $2::uuid
		        OR (m.visibility = 'public'
		            AND NOT m.is_hidden
		            AND (m.expires_at IS NULL OR m.expires_at > NOW())
		            AND (m.scheduled_at IS NULL OR m.scheduled_at <= NOW())))
		   AND NOT `+blockedBetween("$2::uuid", "m.user_id"),
		messageID, viewer,
	).Scan(
		&msg.ID, &msg.UserID, &msg.Username, &msg.Content,
		&msg.Latitude, &msg.Longitude, &msg.Visibility, &msg.Hashtags,
		&msg.LikesCount, &msg.CommentsCount, &msg.CreatedAt,
		&msg.MessageType, &msg.ExpiresAt, &msg.MysteryRadius, &msg.ScheduledAt, &msg.UnlocksCount,
		&unlocked, &msg.Teaser, &msg.AuthorOfficial,
	)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, false, ErrNotFound
	}
	if err != nil {
		return nil, false, err
	}
	if msg.Hashtags == nil {
		msg.Hashtags = []string{}
	}
	return &msg, unlocked, nil
}
