package repository

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
)

func TestCheckRetention(t *testing.T) {
	for _, c := range []struct {
		days, batch int
		ok          bool
	}{
		{30, 500, true},
		{90, 1, true},
		{30, 5000, true},
		{29, 500, false},
		{0, 500, false},
		{30, 0, false},
		{30, 5001, false},
	} {
		if err := CheckRetention(c.days, c.batch); (err == nil) != c.ok {
			t.Errorf("CheckRetention(%d, %d) = %v", c.days, c.batch, err)
		}
	}
}

// TestPurgeExpiredMessages runs against a real PostgreSQL + PostGIS database
// with every migration applied (skipped unless GEONOTE_POSTGIS_TEST_URL is
// set). Never point it at production.
func TestPurgeExpiredMessages(t *testing.T) {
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

	var userID, otherID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('purge-owner@example.test', 'purge_owner', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('purge-other@example.test', 'purge_other', 'x') RETURNING id`).Scan(&otherID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, otherID)

	// Other test data may sit in the same database: count only ours.
	msg := func(expiresSQL string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility, expires_at)
			VALUES ($1, 'purge test', ST_SetSRID(ST_MakePoint(4.35, 50.85), 4326), 'public', `+expiresSQL+`)
			RETURNING id`, userID).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}
	old1 := msg(`NOW() - INTERVAL '31 days'`)
	old2 := msg(`NOW() - INTERVAL '45 days'`)
	old3 := msg(`NOW() - INTERVAL '400 days'`)
	recent := msg(`NOW() - INTERVAL '29 days'`)
	live := msg(`NOW() + INTERVAL '1 hour'`)
	never := msg(`NULL`)
	sponsored := msg(`NOW() - INTERVAL '60 days'`)

	// Interactions of an old message go with it.
	if _, err := pool.Exec(ctx, `INSERT INTO interactions (message_id, user_id, type, content)
		VALUES ($1, $2, 'comment', 'bravo'), ($1, $2, 'like', '')`, old1, otherID); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, `INSERT INTO message_unlocks (message_id, user_id) VALUES ($1, $2)`, old1, otherID); err != nil {
		t.Fatal(err)
	}
	var advID string
	if err := pool.QueryRow(ctx, `INSERT INTO advertisers (name) VALUES ('Purge test shop') RETURNING id`).Scan(&advID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM advertisers WHERE id = $1`, advID)
	if _, err := pool.Exec(ctx, `INSERT INTO sponsored_campaigns (advertiser_id, message_id, starts_at, ends_at, status, amount_cents)
		VALUES ($1, $2, NOW() - INTERVAL '70 days', NOW() - INTERVAL '60 days', 'ended', 1000)`, advID, sponsored); err != nil {
		t.Fatal(err)
	}

	if _, _, err := PurgeExpiredMessages(ctx, pool, 29, 10, 10); err == nil {
		t.Fatal("29 jours accepte")
	}
	// Only our two users: never erase data of other tests sharing the base.
	mine := []string{userID, otherID}
	n, err := countExpired(ctx, pool, 30, mine)
	if err != nil {
		t.Fatal(err)
	}
	if n != 4 {
		t.Fatalf("comptage = %d, 4 attendus", n)
	}

	// Batches of 1 with at most 2 batches: 2 erased, oldest first, more left.
	got, more, err := purgeExpired(ctx, pool, 30, 1, 2, mine)
	if err != nil {
		t.Fatal(err)
	}
	if got != 2 || !more {
		t.Fatalf("premier passage : %d efface(s), suite = %v", got, more)
	}
	exists := func(id string) bool {
		t.Helper()
		var ok bool
		if err := pool.QueryRow(ctx, `SELECT EXISTS (SELECT 1 FROM messages WHERE id = $1)`, id).Scan(&ok); err != nil {
			t.Fatal(err)
		}
		return ok
	}
	if exists(old3) || exists(sponsored) || !exists(old2) {
		t.Fatal("les plus anciens messages n'ont pas ete effaces en premier")
	}

	// The rest: everything expired for more than 30 days, nothing else.
	got, more, err = purgeExpired(ctx, pool, 30, 500, 10, mine)
	if err != nil {
		t.Fatal(err)
	}
	if got != 2 || more {
		t.Fatalf("second passage : %d efface(s), suite = %v", got, more)
	}
	for _, id := range []string{old1, old2, old3, sponsored} {
		if exists(id) {
			t.Fatalf("message expire depuis plus de 30 jours garde : %s", id)
		}
	}
	for name, id := range map[string]string{"29 jours": recent, "en cours": live, "sans expiration": never} {
		if !exists(id) {
			t.Fatalf("message %s efface a tort", name)
		}
	}
	var left int
	if err := pool.QueryRow(ctx, `SELECT
		(SELECT count(*) FROM interactions WHERE message_id = $1) +
		(SELECT count(*) FROM message_unlocks WHERE message_id = $1)`, old1).Scan(&left); err != nil {
		t.Fatal(err)
	}
	if left != 0 {
		t.Fatalf("%d interaction(s) ou ouverture(s) restee(s) apres effacement", left)
	}
	var campaigns int
	if err := pool.QueryRow(ctx, `SELECT count(*) FROM sponsored_campaigns WHERE advertiser_id = $1`, advID).Scan(&campaigns); err != nil {
		t.Fatal(err)
	}
	// The privacy policy has no exception: the campaign row goes with its note.
	if campaigns != 0 {
		t.Fatalf("campagne d'une note effacee restee : %d", campaigns)
	}
}
