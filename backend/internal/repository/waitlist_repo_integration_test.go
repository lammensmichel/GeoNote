package repository

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestWaitlistRepo needs a PostGIS database with every migration applied
// (GEONOTE_POSTGIS_TEST_URL). Never point it at production.
func TestWaitlistRepo(t *testing.T) {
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

	const user = "d0000000-0000-0000-0000-0000000a1717"
	cleanup := func() {
		pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, user)                             //nolint:errcheck
		pool.Exec(ctx, `DELETE FROM beta_signups WHERE email LIKE 'wl\_%@example.invalid'`) //nolint:errcheck
	}
	cleanup()
	t.Cleanup(cleanup)

	repo := NewWaitlistRepo(pool)
	req := model.WaitlistRequest{Email: "wl_zoe@example.invalid", City: "Namur", Locale: "nl", AcceptPrivacy: true}
	if err := repo.Add(ctx, req); err != nil {
		t.Fatal(err)
	}
	// Same address again: no error, the first row is kept unchanged.
	again := req
	again.City = "Arlon"
	if err := repo.Add(ctx, again); err != nil {
		t.Fatal(err)
	}
	var city, locale, version string
	var n int
	if err := pool.QueryRow(ctx,
		`SELECT count(*) OVER (), city, locale, consent_version FROM beta_signups
		 WHERE email = 'wl_zoe@example.invalid'`).Scan(&n, &city, &locale, &version); err != nil {
		t.Fatal(err)
	}
	if n != 1 || city != "Namur" || locale != "nl" || version != model.WaitlistPrivacyVersion {
		t.Fatalf("row: n=%d city=%q locale=%q version=%q", n, city, locale, version)
	}

	// Deleting an account whose email differs only by case purges the entry.
	if _, err := pool.Exec(ctx, `INSERT INTO users (id, username, email, password_hash)
	                             VALUES ($1, 'wl_zoe', 'WL_Zoe@Example.invalid', 'x')`, user); err != nil {
		t.Fatal(err)
	}
	if err := NewUserRepo(pool).Delete(ctx, user); err != nil {
		t.Fatal(err)
	}
	if err := pool.QueryRow(ctx, `SELECT count(*) FROM beta_signups WHERE email = 'wl_zoe@example.invalid'`).Scan(&n); err != nil {
		t.Fatal(err)
	}
	if n != 0 {
		t.Fatal("waitlist entry kept after account deletion")
	}
}
