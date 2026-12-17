package service

import (
	"context"
	"errors"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// TestGetByID checks GET /messages/{id} (#66) against a real PostgreSQL +
// PostGIS database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
func TestGetByID(t *testing.T) {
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
	alice := newUser("get_by_id_a")
	bob := newUser("get_by_id_b")

	insert := func(visibility, extra string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility, hashtags)
			VALUES ($1, 'secret #tag', ST_SetSRID(ST_MakePoint(-0.5, -0.5), 4326), $2, ARRAY['tag'])
			RETURNING id`, alice, visibility).Scan(&id); err != nil {
			t.Fatal(err)
		}
		if extra != "" {
			if _, err := pool.Exec(ctx, `UPDATE messages SET `+extra+` WHERE id = $1`, id); err != nil {
				t.Fatal(err)
			}
		}
		return id
	}
	public := insert("public", "")
	private := insert("private", "")
	hidden := insert("public", "is_hidden = true")
	expired := insert("public", "expires_at = NOW() - interval '1 minute'")
	capsule := insert("public", "message_type = 'capsule', scheduled_at = NOW() + interval '1 day'")
	mystery := insert("public", "message_type = 'mystery'")

	svc := NewMessageService(repository.NewMessageRepo(pool), nil, nil, cache.NewRedisCache(nil, 0), nil)

	visible := []struct {
		name, msg, viewer string
	}{
		{"publique, anonyme", public, ""},
		{"publique, autre", public, bob},
		{"privee, auteur", private, alice},
		{"masquee, auteur", hidden, alice},
		{"expiree, auteur", expired, alice},
		{"capsule future, auteur", capsule, alice},
	}
	for _, c := range visible {
		m, err := svc.GetByID(ctx, c.msg, c.viewer)
		if err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		if m.ID != c.msg || m.Content != "secret #tag" || m.Username != "get_by_id_a" {
			t.Fatalf("%s: recu %+v", c.name, m)
		}
		if m.Latitude != -0.5 || m.Longitude != -0.5 {
			t.Fatalf("%s: position %v,%v", c.name, m.Latitude, m.Longitude)
		}
	}

	notFound := []struct {
		name, msg, viewer string
	}{
		{"privee, autre", private, bob},
		{"privee, anonyme", private, ""},
		{"masquee, autre", hidden, bob},
		{"expiree, autre", expired, bob},
		{"capsule future, anonyme", capsule, ""},
		{"identifiant invalide", "pas-un-uuid", bob},
		{"identifiant inconnu", "00000000-0000-0000-0000-000000000000", ""},
	}
	for _, c := range notFound {
		if _, err := svc.GetByID(ctx, c.msg, c.viewer); !errors.Is(err, repository.ErrNotFound) {
			t.Fatalf("%s: erreur %v, attendu ErrNotFound", c.name, err)
		}
	}

	// Mystery: masked for anyone who has not opened it, real text for the
	// author and, once opened, for bob.
	checkMystery := func(viewer, wantContent string, wantTags int) {
		t.Helper()
		m, err := svc.GetByID(ctx, mystery, viewer)
		if err != nil {
			t.Fatal(err)
		}
		if m.Content != wantContent || len(m.Hashtags) != wantTags {
			t.Fatalf("mystere vu par %q: %q %v", viewer, m.Content, m.Hashtags)
		}
	}
	// Block (#5): once alice blocked bob, her public note is a 404 for bob;
	// she still sees her own note and anonymous readers still see it.
	for _, dir := range [][2]string{{alice, bob}, {bob, alice}} {
		if _, err := pool.Exec(ctx, `INSERT INTO user_blocks (blocker_id, blocked_id) VALUES ($1, $2)`, dir[0], dir[1]); err != nil {
			t.Fatal(err)
		}
		if _, err := svc.GetByID(ctx, public, bob); !errors.Is(err, repository.ErrNotFound) {
			t.Fatalf("blocage %v: erreur %v, attendu ErrNotFound", dir, err)
		}
		for _, viewer := range []string{"", alice} {
			if _, err := svc.GetByID(ctx, public, viewer); err != nil {
				t.Fatalf("blocage %v, lecteur %q: %v", dir, viewer, err)
			}
		}
		if _, err := pool.Exec(ctx, `DELETE FROM user_blocks WHERE blocker_id = $1`, dir[0]); err != nil {
			t.Fatal(err)
		}
	}
	// Starter content (#10): the hint of a closed mystery and the GeoNote
	// badge come with a note opened from a link too.
	if _, err := pool.Exec(ctx, `UPDATE messages SET teaser = 'Sous le pont' WHERE id = $1`, mystery); err != nil {
		t.Fatal(err)
	}
	if m, err := svc.GetByID(ctx, mystery, bob); err != nil || m.Teaser != "Sous le pont" || m.AuthorOfficial {
		t.Fatalf("accroche: %+v, %v", m, err)
	}
	if _, err := pool.Exec(ctx, `UPDATE users SET role = 'official' WHERE id = $1`, alice); err != nil {
		t.Fatal(err)
	}
	if m, err := svc.GetByID(ctx, public, bob); err != nil || !m.AuthorOfficial {
		t.Fatalf("badge GeoNote absent: %+v, %v", m, err)
	}
	if _, err := pool.Exec(ctx, `UPDATE users SET role = 'user' WHERE id = $1`, alice); err != nil {
		t.Fatal(err)
	}

	checkMystery("", "???", 0)
	checkMystery(bob, "???", 0)
	checkMystery(alice, "secret #tag", 1)
	if _, err := pool.Exec(ctx, `INSERT INTO message_unlocks (message_id, user_id) VALUES ($1, $2)`, mystery, bob); err != nil {
		t.Fatal(err)
	}
	checkMystery(bob, "secret #tag", 1)
	checkMystery("", "???", 0)
}
