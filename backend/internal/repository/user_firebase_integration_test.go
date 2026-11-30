package repository

import (
	"context"
	"errors"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestUserRepoFirebase checks the firebase_uid queries and the constraint
// names mapped by CreateExternal (migration 010). Same database as
// TestUserRepoDelete; skipped unless GEONOTE_POSTGIS_TEST_URL is set.
func TestUserRepoFirebase(t *testing.T) {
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
	cleanup := func() {
		pool.Exec(ctx, `DELETE FROM users WHERE email LIKE 'fb\_%@example.invalid'`) //nolint:errcheck
	}
	cleanup()
	t.Cleanup(cleanup)

	repo := NewUserRepo(pool)
	pw := &model.User{Username: "fb_password", Email: "fb_password@example.invalid", PasswordHash: "x"}
	if err := repo.Create(ctx, pw); err != nil {
		t.Fatal(err)
	}

	if _, err := repo.GetByFirebaseUID(ctx, "fb-uid-1"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("got %v, want ErrNotFound", err)
	}
	// Linking is case-insensitive on the email and happens once.
	linked, err := repo.LinkFirebaseByEmail(ctx, "FB_Password@Example.invalid", "fb-uid-1", "google.com")
	if err != nil || linked.ID != pw.ID || linked.AuthProvider != "google.com" {
		t.Fatalf("link: %v %+v", err, linked)
	}
	if uid, err := repo.GetFirebaseUID(ctx, pw.ID); err != nil || uid != "fb-uid-1" {
		t.Fatalf("GetFirebaseUID: %v %q", err, uid)
	}
	if _, err := repo.GetFirebaseUID(ctx, "d0000000-0000-0000-0000-000000000000"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("GetFirebaseUID unknown: %v", err)
	}
	if _, err := repo.LinkFirebaseByEmail(ctx, "fb_password@example.invalid", "fb-uid-2", "google.com"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("relink to another uid: got %v, want ErrNotFound", err)
	}
	if got, err := repo.GetByFirebaseUID(ctx, "fb-uid-1"); err != nil || got.ID != pw.ID {
		t.Fatalf("get by uid: %v %+v", err, got)
	}

	g := &model.User{Username: "fb_google", Email: "fb_google@example.invalid"}
	if err := repo.CreateExternal(ctx, g, "fb-uid-3", "google.com"); err != nil {
		t.Fatal(err)
	}
	var hash, provider string
	if err := pool.QueryRow(ctx, `SELECT password_hash, auth_provider FROM users WHERE id = $1`, g.ID).Scan(&hash, &provider); err != nil {
		t.Fatal(err)
	}
	if hash != "" || provider != "google.com" {
		t.Fatalf("hash %q provider %q", hash, provider)
	}
	if u, err := repo.GetByEmail(ctx, "fb_google@example.invalid"); err != nil || u.AuthProvider != "google.com" || u.PasswordHash != "" {
		t.Fatalf("GetByEmail: %v %+v", err, u)
	}

	for _, tc := range []struct {
		user model.User
		uid  string
		want error
	}{
		{model.User{Username: "fb_google", Email: "fb_x1@example.invalid"}, "fb-uid-4", ErrUsernameTaken},
		{model.User{Username: "fb_x2", Email: "fb_google@example.invalid"}, "fb-uid-5", ErrUserExists},
		{model.User{Username: "fb_x3", Email: "fb_x3@example.invalid"}, "fb-uid-3", ErrFirebaseUIDTaken},
	} {
		u := tc.user
		if err := repo.CreateExternal(ctx, &u, tc.uid, "google.com"); !errors.Is(err, tc.want) {
			t.Fatalf("%+v: got %v, want %v", tc.user, err, tc.want)
		}
	}
}
