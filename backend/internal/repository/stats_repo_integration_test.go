package repository

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"
)

// TestStatsRepo needs a PostGIS database with every migration applied
// (GEONOTE_POSTGIS_TEST_URL). Never point it at production. Everything runs
// in one REPEATABLE READ transaction that is rolled back: the counts only see
// this test's rows on top of the snapshot, even while other test packages
// write to the same base.
func TestStatsRepo(t *testing.T) {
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

	const (
		person   = "d0000000-0000-0000-0000-00000000a534"
		idle     = "d0000000-0000-0000-0000-00000000a535"
		official = "d0000000-0000-0000-0000-00000000a536"
	)
	tx, err := pool.BeginTx(ctx, pgx.TxOptions{IsoLevel: pgx.RepeatableRead})
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(ctx) //nolint:errcheck

	repo := &StatsRepo{db: tx}
	before, err := repo.AdminStats(ctx)
	if err != nil {
		t.Fatal(err)
	}

	mustExec := func(sql string, args ...any) {
		t.Helper()
		if _, err := tx.Exec(ctx, sql, args...); err != nil {
			t.Fatal(err)
		}
	}
	mustExec(`INSERT INTO users (id, username, email, role) VALUES
		($1, 'st_person', 'st_person@example.invalid', 'user'),
		($2, 'st_idle', 'st_idle@example.invalid', 'user'),
		($3, 'st_official', 'st_official@example.invalid', 'official')`, person, idle, official)
	const pt = `ST_SetSRID(ST_MakePoint(4.35, 50.85), 4326)`
	// person : 1 visible, 1 expired an hour ago, 1 hidden, 1 capsule not yet
	// revealed, 1 posted 10 days ago → visible +1; 7 days +3 (visible,
	// expired, capsule; hidden and old ones left out).
	mustExec(`INSERT INTO messages (user_id, content, location, expires_at) VALUES ($1, 'st visible', `+pt+`, NOW() + INTERVAL '1 hour')`, person)
	mustExec(`INSERT INTO messages (user_id, content, location, expires_at, created_at) VALUES ($1, 'st expired', `+pt+`, NOW() - INTERVAL '1 hour', NOW() - INTERVAL '25 hours')`, person)
	mustExec(`INSERT INTO messages (user_id, content, location, expires_at, is_hidden) VALUES ($1, 'st hidden', `+pt+`, NOW() + INTERVAL '1 hour', true)`, person)
	mustExec(`INSERT INTO messages (user_id, content, location, message_type, scheduled_at, expires_at) VALUES ($1, 'st capsule', `+pt+`, 'capsule', NOW() + INTERVAL '1 day', NOW() + INTERVAL '2 days')`, person)
	mustExec(`INSERT INTO messages (user_id, content, location, expires_at, created_at) VALUES ($1, 'st old', `+pt+`, NOW() - INTERVAL '9 days', NOW() - INTERVAL '10 days')`, person)
	// official : 2 notes that never expire, not counted as real notes or activity.
	mustExec(`INSERT INTO messages (user_id, content, location) VALUES ($1, 'st off 1', `+pt+`), ($1, 'st off 2', `+pt+`)`, official)
	mustExec(`INSERT INTO beta_signups (email) VALUES ('st_a@example.invalid'), ('st_b@example.invalid')`)

	after, err := repo.AdminStats(ctx)
	if err != nil {
		t.Fatal(err)
	}
	check := func(name string, got, want int64) {
		t.Helper()
		if got != want {
			t.Errorf("%s : +%d, attendu +%d", name, got, want)
		}
	}
	check("inscrits", after.Inscrits-before.Inscrits, 2)
	check("actifs_7j", after.Actifs7j-before.Actifs7j, 1)
	check("messages_visibles", after.MessagesVisibles-before.MessagesVisibles, 1)
	check("messages_7j", after.Messages7j-before.Messages7j, 3)
	check("messages_officiels", after.MessagesOfficiels-before.MessagesOfficiels, 2)
	check("liste_attente", after.ListeAttente-before.ListeAttente, 2)

	// A like from idle makes them active over 7 days.
	mustExec(`INSERT INTO interactions (message_id, user_id, type)
		SELECT id, $1, 'like' FROM messages WHERE user_id = $2 AND content = 'st visible'`, idle, person)
	again, err := repo.AdminStats(ctx)
	if err != nil {
		t.Fatal(err)
	}
	check("actifs_7j apres like", again.Actifs7j-before.Actifs7j, 2)
}
