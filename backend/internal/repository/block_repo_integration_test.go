package repository

import (
	"context"
	"errors"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestBlockHidesNotesAndCommentsBothWays runs against a real PostgreSQL +
// PostGIS database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
func TestBlockHidesNotesAndCommentsBothWays(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close) // registered first, so it runs after the user cleanups

	newUser := func(name string) string {
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
			VALUES ($1 || '@example.test', $1, 'x') RETURNING id`, name).Scan(&id); err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { pool.Exec(context.Background(), `DELETE FROM users WHERE id = $1`, id) })
		return id
	}
	alice, bob, carol := newUser("block_alice"), newUser("block_bob"), newUser("block_carol")

	// Far from the seed data (Paris) so nearby only sees these notes.
	const lat, lng = 50.4108, 4.4446
	newNote := func(userID, content string) string {
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility)
			VALUES ($1, $2, ST_SetSRID(ST_MakePoint($4, $3), 4326), 'public') RETURNING id`,
			userID, content, lat, lng).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}
	aliceNote := newNote(alice, "note alice")
	newNote(bob, "note bob")
	newNote(carol, "note carol")

	interactions := NewInteractionRepo(pool)
	for _, u := range []string{bob, carol} {
		if _, err := interactions.AddComment(ctx, aliceNote, u, "commentaire"); err != nil {
			t.Fatal(err)
		}
	}

	messages := NewMessageRepo(pool)
	authors := func(viewer string) map[string]bool {
		t.Helper()
		msgs, err := messages.GetNearby(ctx, model.NearbyQuery{
			Latitude: lat, Longitude: lng, Radius: 200, Limit: 50, UserID: viewer,
		})
		if err != nil {
			t.Fatal(err)
		}
		seen := map[string]bool{}
		for _, m := range msgs {
			seen[m.UserID] = true
		}
		return seen
	}
	commenters := func(viewer string) map[string]bool {
		t.Helper()
		cs, err := interactions.GetComments(ctx, aliceNote, viewer)
		if err != nil {
			t.Fatal(err)
		}
		seen := map[string]bool{}
		for _, c := range cs {
			seen[c.UserID] = true
		}
		return seen
	}
	profileCount := func(owner, viewer string) int {
		t.Helper()
		msgs, err := messages.GetByUser(ctx, owner, viewer, owner != viewer)
		if err != nil {
			t.Fatal(err)
		}
		return len(msgs)
	}

	blocks := NewBlockRepo(pool)
	if err := blocks.Block(ctx, alice, bob); err != nil {
		t.Fatal(err)
	}
	if err := blocks.Block(ctx, alice, bob); err != nil {
		t.Fatalf("bloquer deux fois doit etre sans effet: %v", err)
	}

	// Alice no longer sees Bob, and Bob no longer sees Alice.
	if a := authors(alice); a[bob] || !a[carol] || !a[alice] {
		t.Fatalf("carte d'Alice: %v (Bob doit manquer, Carol et Alice rester)", a)
	}
	if b := authors(bob); b[alice] || !b[carol] {
		t.Fatalf("carte de Bob: %v (Alice doit manquer)", b)
	}
	if c := commenters(alice); c[bob] || !c[carol] {
		t.Fatalf("commentaires vus par Alice: %v", c)
	}
	if n := profileCount(bob, alice); n != 0 {
		t.Fatalf("Alice voit %d notes sur le profil de Bob", n)
	}
	if n := profileCount(alice, bob); n != 0 {
		t.Fatalf("Bob voit %d notes sur le profil d'Alice", n)
	}
	// Others and signed-out visitors are not affected.
	if c := authors(carol); !c[alice] || !c[bob] {
		t.Fatalf("carte de Carol: %v", c)
	}
	if v := authors(""); !v[alice] || !v[bob] {
		t.Fatalf("carte sans compte: %v", v)
	}
	if c := commenters(""); !c[bob] || !c[carol] {
		t.Fatalf("commentaires sans compte: %v", c)
	}
	if n := profileCount(alice, alice); n != 1 {
		t.Fatalf("Alice voit %d de ses notes, attendu 1", n)
	}

	list, err := blocks.ListBlocked(ctx, alice)
	if err != nil {
		t.Fatal(err)
	}
	if len(list) != 1 || list[0].ID != bob || list[0].Username != "block_bob" {
		t.Fatalf("liste des bloques: %+v", list)
	}
	if list, _ := blocks.ListBlocked(ctx, bob); len(list) != 0 {
		t.Fatalf("Bob n'a bloque personne: %+v", list)
	}

	if err := blocks.Block(ctx, alice, "00000000-0000-0000-0000-000000000000"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("utilisateur inconnu: %v", err)
	}
	if err := blocks.Block(ctx, alice, "pas-un-uuid"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("id invalide: %v", err)
	}
	if err := blocks.Block(ctx, alice, alice); err == nil {
		t.Fatal("la base doit refuser de se bloquer soi-meme")
	}

	if err := blocks.Unblock(ctx, alice, bob); err != nil {
		t.Fatal(err)
	}
	if a := authors(alice); !a[bob] {
		t.Fatalf("apres deblocage, Alice doit revoir Bob: %v", a)
	}
	if c := commenters(alice); !c[bob] {
		t.Fatalf("apres deblocage, Alice doit revoir le commentaire de Bob: %v", c)
	}

	// Deleting an account removes its blocks (ON DELETE CASCADE).
	if err := blocks.Block(ctx, carol, alice); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, carol); err != nil {
		t.Fatalf("suppression d'un compte qui a bloque quelqu'un: %v", err)
	}
	var left int
	if err := pool.QueryRow(ctx, `SELECT COUNT(*) FROM user_blocks WHERE blocker_id = $1 OR blocked_id = $1`, carol).Scan(&left); err != nil || left != 0 {
		t.Fatalf("blocages restants apres suppression: %d (%v)", left, err)
	}
}

// A blocked user cannot like, react to or comment on the blocker's notes.
func TestBlockedWithAuthor(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)

	var alice, bob, note string
	for _, u := range []struct {
		name string
		id   *string
	}{{"bwa_alice", &alice}, {"bwa_bob", &bob}} {
		if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
			VALUES ($1 || '@example.test', $1, 'x') RETURNING id`, u.name).Scan(u.id); err != nil {
			t.Fatal(err)
		}
		id := *u.id
		t.Cleanup(func() { pool.Exec(context.Background(), `DELETE FROM users WHERE id = $1`, id) })
	}
	if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility)
		VALUES ($1, 'x', ST_SetSRID(ST_MakePoint(4.44, 50.41), 4326), 'public') RETURNING id`, alice).Scan(&note); err != nil {
		t.Fatal(err)
	}

	blocks := NewBlockRepo(pool)
	check := func(want bool) {
		t.Helper()
		got, err := blocks.BlockedWithAuthor(ctx, note, bob)
		if err != nil || got != want {
			t.Fatalf("BlockedWithAuthor = %v (%v), attendu %v", got, err, want)
		}
	}
	check(false)
	if err := blocks.Block(ctx, alice, bob); err != nil {
		t.Fatal(err)
	}
	check(true)
	if got, err := blocks.BlockedWithAuthor(ctx, "pas-un-uuid", bob); err != nil || got {
		t.Fatalf("id invalide: %v %v", got, err)
	}
}

// TestBlockedAmongBothWays: same database as above (skipped without
// GEONOTE_POSTGIS_TEST_URL).
func TestBlockedAmongBothWays(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)

	newUser := func(name string) string {
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
			VALUES ($1 || '@example.test', $1, 'x') RETURNING id`, name).Scan(&id); err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { pool.Exec(context.Background(), `DELETE FROM users WHERE id = $1`, id) })
		return id
	}
	me, shopA, shopB, shopC := newUser("among_me"), newUser("among_a"), newUser("among_b"), newUser("among_c")

	blocks := NewBlockRepo(pool)
	if err := blocks.Block(ctx, me, shopA); err != nil { // I blocked A
		t.Fatal(err)
	}
	if err := blocks.Block(ctx, shopB, me); err != nil { // B blocked me
		t.Fatal(err)
	}

	got, err := blocks.BlockedAmong(ctx, me, []string{shopA, shopB, shopC})
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 2 || !got[shopA] || !got[shopB] || got[shopC] {
		t.Fatalf("BlockedAmong = %v, attendu A et B seulement", got)
	}

	empty, err := blocks.BlockedAmong(ctx, "", []string{shopA})
	if err != nil || len(empty) != 0 {
		t.Fatalf("sans utilisateur: %v, %v", empty, err)
	}
}
