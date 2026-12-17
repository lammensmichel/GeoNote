package main

import (
	"context"
	"os"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/mimi6060/GeoNote/backend/internal/seedcontent"
)

// TestImportIntegration checks ticket #10 against a real PostgreSQL +
// PostGIS database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
//
// The messages sit in the Gulf of Guinea (0.6, 0.6) so no other data
// changes the counts.
func TestImportIntegration(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close(ctx)

	newUser := func(name, role string) string {
		t.Helper()
		var id string
		if err := conn.QueryRow(ctx, `INSERT INTO users (email, username, password_hash, role)
			VALUES ($1 || '@example.test', $1, 'x', $2) RETURNING id::text`, name, role).Scan(&id); err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { conn.Exec(context.Background(), `DELETE FROM users WHERE id = $1::uuid`, id) })
		return id
	}
	official := newUser("seed_official", "official")
	newUser("seed_plain", "user")

	if _, err := officialAccount(ctx, conn, "seed_plain"); err == nil {
		t.Error("un compte ordinaire est accepte comme auteur")
	}
	if _, err := officialAccount(ctx, conn, "seed_nobody"); err == nil {
		t.Error("un compte inconnu est accepte comme auteur")
	}
	got, err := officialAccount(ctx, conn, "seed_official")
	if err != nil || got != official {
		t.Fatalf("compte officiel : %q, %v", got, err)
	}

	future := time.Now().Add(48 * time.Hour)
	rows := []seedcontent.Row{
		{Line: 2, Content: "Standard officiel", Lat: 0.6, Lng: 0.6, Type: "standard", Hashtags: []string{"a"}},
		{Line: 3, Content: "Reponse du mystere", Lat: 0.6, Lng: 0.6, Type: "mystery", Teaser: "Une enigme ?"},
		{Line: 4, Content: "Capsule officielle", Lat: 0.6, Lng: 0.6, Type: "capsule", ScheduledAt: &future},
		{Line: 5, Content: "Troisieme visible", Lat: 0.6, Lng: 0.6, Type: "standard"},
	}
	added, skipped, err := importFile(ctx, conn, official, rows)
	if err != nil || added != 4 || skipped != 0 {
		t.Fatalf("premier import : %d ajoutes, %d deja la, %v", added, skipped, err)
	}
	added, skipped, err = importFile(ctx, conn, official, rows)
	if err != nil || added != 0 || skipped != 4 {
		t.Fatalf("second import : %d ajoutes, %d deja la, %v ; attendu 0, 4", added, skipped, err)
	}

	var teaser string
	var expires, scheduled *time.Time
	if err := conn.QueryRow(ctx, `SELECT COALESCE(teaser, ''), expires_at, scheduled_at FROM messages
		WHERE user_id = $1::uuid AND message_type = 'mystery'`, official).Scan(&teaser, &expires, &scheduled); err != nil {
		t.Fatal(err)
	}
	if teaser != "Une enigme ?" || expires != nil || scheduled != nil {
		t.Errorf("mystere : accroche %q, expire %v, programme %v", teaser, expires, scheduled)
	}
	var capsuleAt *time.Time
	if err := conn.QueryRow(ctx, `SELECT scheduled_at FROM messages
		WHERE user_id = $1::uuid AND message_type = 'capsule'`, official).Scan(&capsuleAt); err != nil {
		t.Fatal(err)
	}
	if capsuleAt == nil || capsuleAt.Sub(future).Abs() > time.Second {
		t.Errorf("capsule programmee a %v, attendu %v", capsuleAt, future)
	}

	// One real user posts too: with the 3 visible official messages that
	// would be "3 messages from 2 people", a fake live event. Official
	// messages do not count, so there is none.
	plain := newUser("seed_real", "user")
	if _, err := conn.Exec(ctx, `INSERT INTO messages (user_id, content, location)
		VALUES ($1::uuid, 'vrai message', ST_SetSRID(ST_MakePoint(0.6, 0.6), 4326))`, plain); err != nil {
		t.Fatal(err)
	}
	var events int
	if err := conn.QueryRow(ctx, `SELECT COUNT(*) FROM detect_events(0.6, 0.6, 200)`).Scan(&events); err != nil {
		t.Fatal(err)
	}
	if events != 0 {
		t.Errorf("evenements : %d, attendu 0 (messages officiels exclus)", events)
	}

	// Leaderboard: the real user is there, the official account is not.
	lb, err := conn.Query(ctx, `SELECT user_id::text FROM get_leaderboard(0.6, 0.6, 200, 20)`)
	if err != nil {
		t.Fatal(err)
	}
	ids, err := pgx.CollectRows(lb, pgx.RowTo[string])
	if err != nil {
		t.Fatal(err)
	}
	if len(ids) != 1 || ids[0] != plain {
		t.Errorf("classement : %v, attendu seulement %s", ids, plain)
	}

	// The heatmap shows the official content: it is real, visible content.
	var intensity int
	if err := conn.QueryRow(ctx,
		`SELECT COALESCE(SUM(intensity), 0) FROM get_heatmap(0.6, 0.6, 200)`).Scan(&intensity); err != nil {
		t.Fatal(err)
	}
	if intensity != 4 {
		t.Errorf("carte de chaleur : %d, attendu 4 (3 officiels visibles + 1)", intensity)
	}
}
