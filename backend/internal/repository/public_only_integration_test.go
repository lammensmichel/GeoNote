package repository

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
)

// TestPublicOnlyAccessAndAggregates checks ticket #53 against a real
// PostgreSQL + PostGIS database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
//
// The messages sit in the Gulf of Guinea (0.5, 0.5) so no other data
// changes the counts.
func TestPublicOnlyAccessAndAggregates(t *testing.T) {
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
	alice := newUser("pub_only_a")
	bob := newUser("pub_only_b")

	insert := func(userID, visibility, extra string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility, hashtags)
			VALUES ($1, 'test', ST_SetSRID(ST_MakePoint(0.5, 0.5), 4326), $2, ARRAY['a','b','c'])
			RETURNING id`, userID, visibility).Scan(&id); err != nil {
			t.Fatal(err)
		}
		if extra != "" {
			if _, err := pool.Exec(ctx, `UPDATE messages SET `+extra+` WHERE id = $1`, id); err != nil {
				t.Fatal(err)
			}
		}
		return id
	}
	visible := insert(alice, "public", "")
	private := insert(alice, "private", "")
	hidden := insert(alice, "public", "is_hidden = true")
	capsule := insert(alice, "public", "message_type = 'capsule', scheduled_at = NOW() + interval '1 day'")
	expired := insert(alice, "public", "expires_at = NOW() - interval '1 minute'")
	insert(bob, "public", "")
	mystery := insert(bob, "public", "message_type = 'mystery', hashtags = ARRAY['secret']")

	repo := NewInteractionRepo(pool)
	cases := []struct {
		name, msg, viewer string
		want              bool
	}{
		{"public, anonyme", visible, "", true},
		{"public, autre", visible, bob, true},
		{"mystere public, anonyme", mystery, "", true},
		{"prive, auteur", private, alice, true},
		{"prive, autre", private, bob, false},
		{"prive, anonyme", private, "", false},
		{"masque, auteur", hidden, alice, true},
		{"masque, autre", hidden, bob, false},
		{"capsule future, auteur", capsule, alice, true},
		{"capsule future, autre", capsule, bob, false},
		{"expire, autre", expired, bob, false},
		{"id inconnu", "00000000-0000-0000-0000-000000000000", bob, false},
		{"id mal forme", "pas-un-uuid", bob, false},
	}
	for _, c := range cases {
		got, err := repo.CanSeeMessage(ctx, c.msg, c.viewer)
		if err != nil {
			t.Fatalf("%s: %v", c.name, err)
		}
		if got != c.want {
			t.Errorf("%s: CanSeeMessage = %v, attendu %v", c.name, got, c.want)
		}
	}

	// Heatmap: only the 3 public, visible messages (alice 1, bob 2).
	var intensity int
	if err := pool.QueryRow(ctx,
		`SELECT COALESCE(SUM(intensity), 0) FROM get_heatmap(0.5, 0.5, 200)`).Scan(&intensity); err != nil {
		t.Fatal(err)
	}
	if intensity != 3 {
		t.Errorf("carte de chaleur: %d messages, attendu 3", intensity)
	}

	// Events: same 3 messages from 2 people, each counted once despite its
	// 3 hashtags.
	var events, msgs, users int
	if err := pool.QueryRow(ctx,
		`SELECT COUNT(*), COALESCE(SUM(message_count), 0), COALESCE(SUM(user_count), 0)
		 FROM detect_events(0.5, 0.5, 200)`).Scan(&events, &msgs, &users); err != nil {
		t.Fatal(err)
	}
	if events != 1 || msgs != 3 || users != 2 {
		t.Errorf("evenements: %d evenement(s), %d messages, %d personnes ; attendu 1, 3, 2", events, msgs, users)
	}

	// A mystery's hashtags come from its hidden text: never shown.
	var leaked bool
	if err := pool.QueryRow(ctx,
		`SELECT COALESCE(bool_or('secret' = ANY(top_hashtags)), false)
		 FROM detect_events(0.5, 0.5, 200)`).Scan(&leaked); err != nil {
		t.Fatal(err)
	}
	if leaked {
		t.Error("evenements: le hashtag d'un mystere non deverrouille apparait")
	}

	// Leaderboard: public, not hidden, revealed; expired ones still count.
	rows, err := pool.Query(ctx,
		`SELECT user_id::text, total_posts FROM get_leaderboard(0.5, 0.5, 200, 20)`)
	if err != nil {
		t.Fatal(err)
	}
	posts := map[string]int64{}
	for rows.Next() {
		var id string
		var n int64
		if err := rows.Scan(&id, &n); err != nil {
			t.Fatal(err)
		}
		posts[id] = n
	}
	rows.Close()
	if posts[alice] != 2 || posts[bob] != 2 {
		t.Errorf("classement: alice %d, bob %d ; attendu 2 et 2", posts[alice], posts[bob])
	}
}
