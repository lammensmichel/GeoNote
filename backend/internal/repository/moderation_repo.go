package repository

import (
	"context"
	"errors"
	"fmt"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// ErrHasCampaign: the note belongs to a sponsored campaign; deleting it would
// erase the campaign row (ON DELETE CASCADE), so only keep or hide are allowed.
var ErrHasCampaign = errors.New("moderation: note of a sponsored campaign")

// ErrOfficialAccount: the GeoNote account (role official) is never banned.
var ErrOfficialAccount = errors.New("moderation: official account")

// ErrAuthorBanned: « keep » of a note whose author is banned; the note stays
// hidden (lifting a ban is done in SQL).
var ErrAuthorBanned = errors.New("moderation: author banned")

// ModerationRepo reads the reports to handle and applies the moderators'
// decisions (#89).
type ModerationRepo struct {
	db moderationDB
}

// moderationDB: the pool, or a transaction in the tests.
type moderationDB interface {
	Begin(ctx context.Context) (pgx.Tx, error)
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
}

func NewModerationRepo(pool *pgxpool.Pool) *ModerationRepo {
	return &ModerationRepo{db: pool}
}

// maxDescriptions: report texts returned per note.
const maxDescriptions = 5

// openReportsSQL groups the open reports by note: harassment first, then the
// most recently reported. content_reports stays small (one row per person
// and note, erased with the note); its unique key (message_id, reporter_id)
// serves the join.
const openReportsSQL = `
SELECT m.id, m.content, m.message_type, m.visibility, m.is_hidden, m.created_at, m.expires_at,
       u.id, u.username,
       COUNT(*)::int, MAX(r.created_at),
       array_agg(r.reason ORDER BY r.created_at DESC),
       array_agg(COALESCE(r.description, '') ORDER BY r.created_at DESC)
FROM content_reports r
JOIN messages m ON m.id = r.message_id
JOIN users u ON u.id = m.user_id
WHERE r.resolved_at IS NULL
GROUP BY m.id, u.id
ORDER BY bool_or(r.reason = 'harassment') DESC, MAX(r.created_at) DESC
LIMIT $1`

// OpenReports lists at most limit notes that have open reports.
func (r *ModerationRepo) OpenReports(ctx context.Context, limit int) ([]model.AdminReport, error) {
	rows, err := r.db.Query(ctx, openReportsSQL, limit)
	if err != nil {
		return nil, err
	}
	defer rows.Close()
	out := []model.AdminReport{}
	for rows.Next() {
		var a model.AdminReport
		var reasons, descriptions []string
		if err := rows.Scan(&a.MessageID, &a.Content, &a.MessageType, &a.Visibility, &a.Hidden,
			&a.CreatedAt, &a.ExpiresAt, &a.AuthorID, &a.Author,
			&a.Reports, &a.LastReportAt, &reasons, &descriptions); err != nil {
			return nil, err
		}
		a.Reasons = make(map[string]int)
		for _, reason := range reasons {
			a.Reasons[reason]++
		}
		a.Descriptions = []string{}
		for _, d := range descriptions {
			if d != "" && len(a.Descriptions) < maxDescriptions {
				a.Descriptions = append(a.Descriptions, d)
			}
		}
		out = append(out, a)
	}
	return out, rows.Err()
}

// Moderate applies action (model.Moderation*) to the note and marks its open
// reports handled, in one transaction. Returns where the note was, for the
// map refresh; ErrNotFound if it does not exist (any more).
func (r *ModerationRepo) Moderate(ctx context.Context, messageID, action string) (*MessagePlace, error) {
	tx, err := r.db.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback(ctx) //nolint:errcheck

	var sql string
	switch action {
	case model.ModerationKeep:
		// Never shown again while its author is banned. The author's row is
		// read under a lock, so a ban in progress (BanAuthor, FOR UPDATE) is
		// waited for and then seen.
		var banned bool
		err := tx.QueryRow(ctx,
			`SELECT u.banned_at IS NOT NULL FROM messages m JOIN users u ON u.id = m.user_id
			 WHERE m.id = $1::uuid FOR SHARE OF u`, messageID).Scan(&banned)
		if errors.Is(err, pgx.ErrNoRows) {
			return nil, ErrNotFound
		}
		if err != nil {
			return nil, err
		}
		if banned {
			return nil, ErrAuthorBanned
		}
		sql = `UPDATE messages SET is_hidden = false WHERE id = $1::uuid
		       RETURNING ST_Y(location), ST_X(location), visibility, scheduled_at`
	case model.ModerationHide:
		sql = `UPDATE messages SET is_hidden = true WHERE id = $1::uuid
		       RETURNING ST_Y(location), ST_X(location), visibility, scheduled_at`
	case model.ModerationDelete:
		// Interactions, reactions and reports go with it (ON DELETE CASCADE).
		// A campaign row would too: refused, the note can be hidden instead.
		var campaign bool
		if err := tx.QueryRow(ctx,
			`SELECT EXISTS (SELECT 1 FROM sponsored_campaigns WHERE message_id = $1::uuid)`,
			messageID).Scan(&campaign); err != nil {
			return nil, err
		}
		if campaign {
			return nil, ErrHasCampaign
		}
		sql = `DELETE FROM messages WHERE id = $1::uuid
		       RETURNING ST_Y(location), ST_X(location), visibility, scheduled_at`
	default:
		return nil, fmt.Errorf("moderation: unknown action %q", action)
	}
	var p MessagePlace
	err = tx.QueryRow(ctx, sql, messageID).Scan(&p.Latitude, &p.Longitude, &p.Visibility, &p.ScheduledAt)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	if action != model.ModerationDelete {
		if _, err := tx.Exec(ctx,
			`UPDATE content_reports SET resolved_at = $2 WHERE message_id = $1::uuid AND resolved_at IS NULL`,
			messageID, time.Now()); err != nil {
			return nil, err
		}
	}
	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}
	return &p, nil
}

// BanAuthor bans the author of the note (users.banned_at, kept if already
// set), hides all their notes and marks the open reports on them handled, in
// one transaction. Returns where the notes it has just hidden were, for the
// map refresh; ErrNotFound if the note does not exist, ErrOfficialAccount for
// the GeoNote account. Nothing is erased: lifting a ban is done in SQL.
func (r *ModerationRepo) BanAuthor(ctx context.Context, messageID string) ([]MessagePlace, error) {
	tx, err := r.db.Begin(ctx)
	if err != nil {
		return nil, err
	}
	defer tx.Rollback(ctx) //nolint:errcheck

	// Lock the author's row: a note or comment being inserted by them (it
	// reads banned_at FOR SHARE) and a « keep » of one of their notes wait for
	// this transaction, then see the ban.
	var authorID, role string
	err = tx.QueryRow(ctx,
		`SELECT u.id, u.role FROM messages m JOIN users u ON u.id = m.user_id
		 WHERE m.id = $1::uuid FOR UPDATE OF u`, messageID).Scan(&authorID, &role)
	if errors.Is(err, pgx.ErrNoRows) {
		return nil, ErrNotFound
	}
	if err != nil {
		return nil, err
	}
	if role == "official" {
		return nil, ErrOfficialAccount
	}
	if _, err := tx.Exec(ctx,
		`UPDATE users SET banned_at = COALESCE(banned_at, $2) WHERE id = $1`, authorID, time.Now()); err != nil {
		return nil, err
	}
	rows, err := tx.Query(ctx,
		`UPDATE messages SET is_hidden = true WHERE user_id = $1 AND is_hidden = false
		 RETURNING ST_Y(location), ST_X(location), visibility, scheduled_at`, authorID)
	if err != nil {
		return nil, err
	}
	places := []MessagePlace{}
	for rows.Next() {
		var p MessagePlace
		if err := rows.Scan(&p.Latitude, &p.Longitude, &p.Visibility, &p.ScheduledAt); err != nil {
			rows.Close()
			return nil, err
		}
		places = append(places, p)
	}
	rows.Close()
	if err := rows.Err(); err != nil {
		return nil, err
	}
	if _, err := tx.Exec(ctx,
		`UPDATE content_reports r SET resolved_at = $2
		 FROM messages m
		 WHERE m.id = r.message_id AND m.user_id = $1 AND r.resolved_at IS NULL`,
		authorID, time.Now()); err != nil {
		return nil, err
	}
	if err := tx.Commit(ctx); err != nil {
		return nil, err
	}
	return places, nil
}
