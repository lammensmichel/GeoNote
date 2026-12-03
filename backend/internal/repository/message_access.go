package repository

import "context"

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
