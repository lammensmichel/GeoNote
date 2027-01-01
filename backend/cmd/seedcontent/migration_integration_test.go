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

// TestEmitSQL: the generator writes a migration that the additive check
// accepts, refuses a-relever/ and refuses a text that the production
// migrations would refuse. A small fixture, not the real files: after
// the merge they may hold texts that only -apply can import.
func TestEmitSQL(t *testing.T) {
	dir := t.TempDir()
	write := func(name, line string) string {
		t.Helper()
		p := filepath.Join(dir, name)
		body := strings.Join(seedcontent.Header, ",") + "\n" + line + "\n"
		if err := os.WriteFile(p, []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
		return p
	}
	ok := write("ok.csv", `"L'eau d'ici",50.45935,4.86265,standard,fr,,,namur`)
	out := filepath.Join(dir, "016.sql")
	if err := emit("GeoNote", out, []string{ok}); err != nil {
		t.Fatal(err)
	}
	b, err := os.ReadFile(out)
	if err != nil || !strings.Contains(string(b), "'L''eau d''ici'::text") {
		t.Fatalf("migration inattendue (%v) :\n%s", err, b)
	}
	for name, line := range map[string]string{
		"mot.csv":   `"Mise a jour : UPDATE du plan",50.45935,4.86265,standard,fr,,,`,
		"index.csv": `"concurrently",50.45935,4.86265,standard,en,,,`,
	} {
		if err := emit("GeoNote", filepath.Join(dir, "x.sql"), []string{write(name, line)}); err == nil {
			t.Errorf("%s : accepte", name)
		}
	}
	if err := emit("GeoNote", filepath.Join(dir, "y.sql"), []string{contentDir + "/a-relever/x.csv"}); err == nil {
		t.Error("un fichier de a-relever/ est accepte")
	}
}

var pastCapsule = regexp.MustCompile(`'([0-9T:+-]+)'::timestamptz`)

// Data migrations of starter content, in order: 016 (4 Walloon and
// Brussels cities, #79), 020 (Gent and Leuven, #10).
var contentMigrations = []string{"016_contenu_depart.up.sql", "020_contenu_gent_leuven.up.sql"}

// TestMigration016Integration: the CI database has every migration applied
// (scripts/migrate.sh, so 016 ran on a base up to date with 015, and 020
// after it). The official account exists with every message of 016 and
// 020; running them again, then the import, adds nothing. Skipped unless
// GEONOTE_POSTGIS_TEST_URL is set. Never point it at production.
func TestMigration016Integration(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	var sqls []string
	want := 0
	for _, name := range contentMigrations {
		b, err := migrations.Files.ReadFile(name)
		if err != nil {
			t.Fatal(err)
		}
		sql := string(b)
		sqls = append(sqls, sql)
		want += strings.Count(sql, "INSERT INTO messages")
		for _, m := range pastCapsule.FindAllStringSubmatch(sql, -1) {
			if at, err := time.Parse(time.RFC3339, m[1]); err == nil && !at.After(time.Now()) {
				want-- // capsule already past: skipped, like the import
			}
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
		t.Fatalf("compte officiel absent apres 016/020 : %v", err)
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

	// Second pass of the migrations: nothing new, no second account.
	for i, sql := range sqls {
		if _, err := conn.Exec(ctx, sql); err != nil {
			t.Fatalf("seconde passe de %s : %v", contentMigrations[i], err)
		}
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
		if _, _, err := importFile(ctx, conn, id, rows); err != nil {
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
