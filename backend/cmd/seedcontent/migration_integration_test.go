package main

import (
	"context"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/mimi6060/GeoNote/backend/internal/seedcontent"
	"github.com/mimi6060/GeoNote/backend/migrations"
)

const contentDir = "../../../docs/marketing/contenu-depart"

// TestEmitSQL: the generator reads the real files, refuses a-relever/ and
// writes a migration that the additive check accepts (emit runs it).
func TestEmitSQL(t *testing.T) {
	paths, err := filepath.Glob(filepath.Join(contentDir, "*.csv"))
	if err != nil || len(paths) == 0 {
		t.Fatalf("aucun CSV dans %s (%v)", contentDir, err)
	}
	out := filepath.Join(t.TempDir(), "016.sql")
	if err := emit("GeoNote", out, paths); err != nil {
		t.Fatal(err)
	}
	b, err := os.ReadFile(out)
	if err != nil || !strings.Contains(string(b), "INSERT INTO messages") {
		t.Fatalf("migration vide (%v)", err)
	}
	if err := emit("GeoNote", filepath.Join(t.TempDir(), "x.sql"), []string{contentDir + "/a-relever/x.csv"}); err == nil {
		t.Error("un fichier de a-relever/ est accepte")
	}
}

var pastCapsule = regexp.MustCompile(`'([0-9T:+-]+)'::timestamptz`)

// TestMigration016Integration: the CI database has every migration applied
// (scripts/migrate.sh, so 016 ran on a base up to date with 015). The
// official account exists with every message of 016; running 016 again,
// then the import, adds nothing. Skipped unless GEONOTE_POSTGIS_TEST_URL
// is set. Never point it at production.
func TestMigration016Integration(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	sql, err := migrations.Files.ReadFile("016_contenu_depart.up.sql")
	if err != nil {
		t.Fatal(err)
	}
	want := strings.Count(string(sql), "INSERT INTO messages")
	for _, m := range pastCapsule.FindAllStringSubmatch(string(sql), -1) {
		if at, err := time.Parse(time.RFC3339, m[1]); err == nil && !at.After(time.Now()) {
			want-- // capsule already past: skipped, like the import
		}
	}

	ctx := context.Background()
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer conn.Close(ctx)

	var id, email, hash string
	if err := conn.QueryRow(ctx, `SELECT id::text, email, password_hash FROM users
		WHERE username = 'GeoNote' AND role = 'official'`).Scan(&id, &email, &hash); err != nil {
		t.Fatalf("compte officiel absent apres 016 : %v", err)
	}
	if email != seedcontent.OfficialEmail || hash != "" {
		t.Errorf("compte officiel : adresse %q, mot de passe vide = %v", email, hash == "")
	}
	count := func() int {
		t.Helper()
		var n int
		if err := conn.QueryRow(ctx, `SELECT count(*) FROM messages WHERE user_id = $1::uuid`, id).Scan(&n); err != nil {
			t.Fatal(err)
		}
		return n
	}
	if got := count(); got != want {
		t.Fatalf("%d messages officiels, attendu %d", got, want)
	}
	var bad int
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM messages WHERE user_id = $1::uuid
		AND (visibility <> 'public' OR expires_at IS NOT NULL OR mystery_radius <> 50
		     OR (message_type = 'mystery') <> (teaser IS NOT NULL))`, id).Scan(&bad); err != nil {
		t.Fatal(err)
	}
	if bad != 0 {
		t.Errorf("%d message(s) officiels mal formes (public, sans expiration, rayon 50, accroche des mysteres)", bad)
	}

	// Second pass of the migration: nothing new, no second account.
	if _, err := conn.Exec(ctx, string(sql)); err != nil {
		t.Fatalf("seconde passe : %v", err)
	}
	if got := count(); got != want {
		t.Errorf("seconde passe : %d messages, attendu %d", got, want)
	}
	var officials int
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM users WHERE email = $1`, seedcontent.OfficialEmail).Scan(&officials); err != nil || officials != 1 {
		t.Errorf("%d compte(s) %s (%v), attendu 1", officials, seedcontent.OfficialEmail, err)
	}

	// Then the usual import of the same files: every message is skipped.
	paths, _ := filepath.Glob(filepath.Join(contentDir, "*.csv"))
	for _, p := range paths {
		rows, _, errs, err := parseFile(p, time.Now())
		if err != nil || len(errs) > 0 {
			t.Fatalf("%s : %v %v", p, err, errs)
		}
		if _, err := importFile(ctx, conn, id, rows); err != nil {
			t.Fatal(err)
		}
	}
	var dup int
	if err := conn.QueryRow(ctx, `SELECT count(*) FROM (
		SELECT 1 FROM messages WHERE user_id = $1::uuid
		GROUP BY content, ST_AsText(location) HAVING count(*) > 1) d`, id).Scan(&dup); err != nil {
		t.Fatal(err)
	}
	if dup != 0 {
		t.Errorf("%d doublon(s) apres seedcontent -apply", dup)
	}
}
