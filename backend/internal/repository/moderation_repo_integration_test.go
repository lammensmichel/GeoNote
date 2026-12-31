package repository

import (
	"context"
	"errors"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestModerationRepo needs a PostGIS database with every migration applied
// (GEONOTE_POSTGIS_TEST_URL). Never point it at production. Everything runs
// in one transaction that is rolled back; only this test's notes are looked
// at in the list.
func TestModerationRepo(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()
	tx, err := pool.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(ctx) //nolint:errcheck

	const (
		author = "d0000000-0000-0000-0000-0000000a8901"
		r1     = "d0000000-0000-0000-0000-0000000a8902"
		r2     = "d0000000-0000-0000-0000-0000000a8903"
		r3     = "d0000000-0000-0000-0000-0000000a8904"
		spam   = "e0000000-0000-0000-0000-0000000a8901"
		harass = "e0000000-0000-0000-0000-0000000a8902"
		clean  = "e0000000-0000-0000-0000-0000000a8903"
	)
	mustExec := func(sql string, args ...any) {
		t.Helper()
		if _, err := tx.Exec(ctx, sql, args...); err != nil {
			t.Fatal(err)
		}
	}
	mustExec(`INSERT INTO users (id, username, email) VALUES
		($1, 'mr_author', 'mr_author@example.invalid'), ($2, 'mr_r1', 'mr_r1@example.invalid'),
		($3, 'mr_r2', 'mr_r2@example.invalid'), ($4, 'mr_r3', 'mr_r3@example.invalid')`, author, r1, r2, r3)
	const pt = `ST_SetSRID(ST_MakePoint(4.35, 50.85), 4326)`
	mustExec(`INSERT INTO messages (id, user_id, content, location, is_hidden) VALUES
		($1, $4, 'mr promo', `+pt+`, true), ($2, $4, 'mr mean', `+pt+`, false), ($3, $4, 'mr fine', `+pt+`, false)`,
		spam, harass, clean, author)
	mustExec(`INSERT INTO content_reports (reporter_id, message_id, reason, description, created_at) VALUES
		($1, $4, 'spam', 'pub', NOW() - INTERVAL '3 minutes'),
		($2, $4, 'spam', '', NOW() - INTERVAL '2 minutes'),
		($3, $4, 'other', 'encore', NOW() - INTERVAL '1 minute'),
		($1, $5, 'harassment', '', NOW() - INTERVAL '1 hour')`, r1, r2, r3, spam, harass)
	// a report already handled: not listed
	mustExec(`INSERT INTO content_reports (reporter_id, message_id, reason, resolved_at) VALUES ($1, $2, 'spam', NOW())`, r1, clean)

	repo := &ModerationRepo{db: tx}
	mine := func() map[string]model.AdminReport {
		t.Helper()
		all, err := repo.OpenReports(ctx, 1000)
		if err != nil {
			t.Fatal(err)
		}
		out := map[string]model.AdminReport{}
		var order []string
		for _, a := range all {
			if a.AuthorID == author {
				out[a.MessageID] = a
				order = append(order, a.MessageID)
			}
		}
		if len(order) == 2 && order[0] != harass {
			t.Fatalf("harassment not first: %v", order)
		}
		return out
	}
	got := mine()
	if len(got) != 2 {
		t.Fatalf("listed %d notes, want 2 (handled report left out)", len(got))
	}
	s := got[spam]
	if s.Reports != 3 || s.Reasons["spam"] != 2 || s.Reasons["other"] != 1 || !s.Hidden ||
		s.Content != "mr promo" || s.Author != "mr_author" ||
		len(s.Descriptions) != 2 || s.Descriptions[0] != "encore" || s.Descriptions[1] != "pub" {
		t.Fatalf("spam note: %+v", s)
	}

	// keep: shown again, its reports handled, no longer listed
	if _, err := repo.Moderate(ctx, spam, model.ModerationKeep); err != nil {
		t.Fatal(err)
	}
	var hidden bool
	var open int
	if err := tx.QueryRow(ctx, `SELECT is_hidden, (SELECT COUNT(*) FROM content_reports WHERE message_id = $1 AND resolved_at IS NULL) FROM messages WHERE id = $1`, spam).Scan(&hidden, &open); err != nil {
		t.Fatal(err)
	}
	if hidden || open != 0 {
		t.Fatalf("after keep: hidden=%v open=%d", hidden, open)
	}
	if _, ok := mine()[spam]; ok {
		t.Fatal("kept note still listed")
	}

	// hide
	p, err := repo.Moderate(ctx, harass, model.ModerationHide)
	if err != nil || p == nil || p.Visibility != "public" || p.Latitude < 50.8 {
		t.Fatalf("hide: %+v %v", p, err)
	}
	if err := tx.QueryRow(ctx, `SELECT is_hidden FROM messages WHERE id = $1`, harass).Scan(&hidden); err != nil || !hidden {
		t.Fatalf("after hide: hidden=%v err=%v", hidden, err)
	}
	if len(mine()) != 0 {
		t.Fatal("handled notes still listed")
	}

	// delete refused for a note of a sponsored campaign
	mustExec(`INSERT INTO advertisers (id, name, contact_email) VALUES ('f1000000-0000-0000-0000-0000000a8901', 'mr shop', 'shop@example.invalid')`)
	mustExec(`INSERT INTO sponsored_campaigns (advertiser_id, message_id, radius_meters, starts_at, ends_at, status, amount_cents)
		VALUES ('f1000000-0000-0000-0000-0000000a8901', $1, 500, NOW(), NOW() + INTERVAL '7 days', 'active', 1000)`, clean)
	if _, err := repo.Moderate(ctx, clean, model.ModerationDelete); !errors.Is(err, ErrHasCampaign) {
		t.Fatalf("sponsored delete: err = %v, want ErrHasCampaign", err)
	}
	if _, err := repo.Moderate(ctx, clean, model.ModerationHide); err != nil {
		t.Fatalf("sponsored hide: %v", err)
	}

	// delete: the note and all its reports are gone
	if _, err := repo.Moderate(ctx, harass, model.ModerationDelete); err != nil {
		t.Fatal(err)
	}
	var n int
	if err := tx.QueryRow(ctx, `SELECT (SELECT COUNT(*) FROM messages WHERE id = $1) + (SELECT COUNT(*) FROM content_reports WHERE message_id = $1)`, harass).Scan(&n); err != nil || n != 0 {
		t.Fatalf("after delete: %d rows left (err %v)", n, err)
	}
	if _, err := repo.Moderate(ctx, harass, model.ModerationHide); !errors.Is(err, ErrNotFound) {
		t.Fatalf("gone note: err = %v, want ErrNotFound", err)
	}
	if _, err := repo.Moderate(ctx, "f0000000-0000-0000-0000-000000000000", model.ModerationKeep); !errors.Is(err, ErrNotFound) {
		t.Fatalf("unknown note: err = %v", err)
	}
}

// TestAutoHideAfterKeep: a note a moderator kept is hidden again only after 3
// new open reports (GEONOTE_POSTGIS_TEST_URL, rows removed at the end).
func TestAutoHideAfterKeep(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()
	ids := []string{
		"d0000000-0000-0000-0000-0000000a8911", "d0000000-0000-0000-0000-0000000a8912",
		"d0000000-0000-0000-0000-0000000a8913", "d0000000-0000-0000-0000-0000000a8914",
		"d0000000-0000-0000-0000-0000000a8915", "d0000000-0000-0000-0000-0000000a8916",
		"d0000000-0000-0000-0000-0000000a8917",
	}
	const note = "e0000000-0000-0000-0000-0000000a8911"
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = ANY($1::uuid[])`, ids) //nolint:errcheck
	for i, id := range ids {
		if _, err := pool.Exec(ctx, `INSERT INTO users (id, username, email) VALUES ($1, $2, $3)`,
			id, "ah_"+string(rune('a'+i)), "ah_"+string(rune('a'+i))+"@example.invalid"); err != nil {
			t.Fatal(err)
		}
	}
	if _, err := pool.Exec(ctx, `INSERT INTO messages (id, user_id, content, location) VALUES ($1, $2, 'ah note', ST_SetSRID(ST_MakePoint(4.35, 50.85), 4326))`, note, ids[0]); err != nil {
		t.Fatal(err)
	}
	ir := NewInteractionRepo(pool)
	report := func(who string) {
		t.Helper()
		if err := ir.ReportMessage(ctx, note, who, "spam", ""); err != nil {
			t.Fatal(err)
		}
	}
	for _, who := range ids[1:4] {
		report(who)
	}
	mod := NewModerationRepo(pool)
	if _, err := mod.Moderate(ctx, note, model.ModerationKeep); err != nil {
		t.Fatal(err)
	}
	if n, err := ir.GetReportCount(ctx, note); err != nil || n != 0 {
		t.Fatalf("open reports after keep: %d (%v)", n, err)
	}
	if p, err := ir.HideIfReported(ctx, note, 3); err != nil || p != nil {
		t.Fatalf("kept note hidden again with no new report: %+v %v", p, err)
	}
	for _, who := range ids[4:6] {
		report(who)
	}
	if p, _ := ir.HideIfReported(ctx, note, 3); p != nil {
		t.Fatal("hidden after only 2 new reports")
	}
	report(ids[6])
	if p, err := ir.HideIfReported(ctx, note, 3); err != nil || p == nil {
		t.Fatalf("not hidden after 3 new reports: %v", err)
	}
}
