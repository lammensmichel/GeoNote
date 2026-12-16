package service

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// TestUnlockMysteryMasksWhenTooFar checks POST /messages/{id}/unlock (#70)
// against a real PostgreSQL + PostGIS database with every migration applied
// (skipped unless GEONOTE_POSTGIS_TEST_URL is set). Never point it at
// production. Too far, the answer must not carry the text or the hashtags,
// except for the author and for someone who already opened the mystery.
func TestUnlockMysteryMasksWhenTooFar(t *testing.T) {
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

	newUser := func(name string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
			VALUES ($1 || '@example.test', $1, 'x') RETURNING id`, name).Scan(&id); err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { pool.Exec(context.Background(), `DELETE FROM users WHERE id = $1`, id) })
		return id
	}
	alice := newUser("unlock_far_a")
	bob := newUser("unlock_far_b")
	carol := newUser("unlock_far_c")

	const lat, lng = -0.3, 0.3
	const farLat = lat + 0.0027 // about 300 m north: inside the 1 km search, outside the 50 m radius
	var mystery string
	if err := pool.QueryRow(ctx, `INSERT INTO messages
			(user_id, content, location, visibility, hashtags, message_type, mystery_radius)
		VALUES ($1, 'secret #tag', ST_SetSRID(ST_MakePoint($2, $3), 4326), 'public', ARRAY['tag'], 'mystery', 50)
		RETURNING id`, alice, lng, lat).Scan(&mystery); err != nil {
		t.Fatal(err)
	}

	svc := NewMessageService(repository.NewMessageRepo(pool), nil, nil, cache.NewRedisCache(nil, 0), nil)

	try := func(name, user string, atLat float64, wantContent string, wantTags int, wantUnlocked bool) {
		t.Helper()
		m, unlocked, err := svc.UnlockMystery(ctx, mystery, user, atLat, lng)
		if err != nil {
			t.Fatalf("%s: %v", name, err)
		}
		if m.Content != wantContent || len(m.Hashtags) != wantTags || unlocked != wantUnlocked {
			t.Fatalf("%s: contenu %q, hashtags %v, unlocked %v ; attendu %q, %d hashtag(s), %v",
				name, m.Content, m.Hashtags, unlocked, wantContent, wantTags, wantUnlocked)
		}
	}
	opened := func(user string) bool {
		t.Helper()
		var n int
		if err := pool.QueryRow(ctx, `SELECT count(*) FROM message_unlocks WHERE message_id = $1 AND user_id = $2`,
			mystery, user).Scan(&n); err != nil {
			t.Fatal(err)
		}
		return n > 0
	}

	try("bob trop loin", bob, farLat, "???", 0, false)
	if opened(bob) {
		t.Fatal("trop loin: le mystere ne doit pas etre ouvert")
	}
	try("auteur trop loin", alice, farLat, "secret #tag", 1, false)
	try("bob sur place", bob, lat, "secret #tag", 1, true)
	try("bob deja ouvert, de nouveau loin", bob, farLat, "secret #tag", 1, false)
	try("carol trop loin", carol, farLat, "???", 0, false)
}
