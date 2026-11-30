package service

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// TestFirebaseLinkErasesPasswordIntegration: someone registers with another
// person's email and a password; when the real owner signs in with Google
// (verified email), the account is linked and the old password stops
// working. Then the owner deletes the account with a fresh Google token.
// Real PostgreSQL + PostGIS with every migration; skipped unless
// GEONOTE_POSTGIS_TEST_URL is set. Never point it at production.
func TestFirebaseLinkErasesPasswordIntegration(t *testing.T) {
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
	const email = "fblink_victim@example.invalid"
	cleanup := func() { pool.Exec(ctx, `DELETE FROM users WHERE email = $1`, email) } //nolint:errcheck
	cleanup()
	t.Cleanup(cleanup)

	repo := repository.NewUserRepo(pool)
	svc := NewAuthService(repo, "secret", time.Hour)
	svc.EnableFirebase(tokenVerifier{
		"owner": {UID: "fblink-uid", Email: email, EmailVerified: true, Name: "Victim", Provider: "google.com", AuthTime: time.Now()},
	}, repo)

	// The squatter registers first with the victim's email.
	if _, err := svc.Register(ctx, model.RegisterRequest{
		Username: "fblink_squat", Email: email, Password: "squatter-pw", AcceptTerms: true, AgeConfirmed: true,
	}); err != nil {
		t.Fatal(err)
	}
	if _, err := svc.Login(ctx, model.LoginRequest{Email: email, Password: "squatter-pw"}); err != nil {
		t.Fatalf("password login before linking: %v", err)
	}

	resp, err := svc.FirebaseLogin(ctx, model.FirebaseLoginRequest{IDToken: "owner"})
	if err != nil {
		t.Fatal(err)
	}
	if resp.User.AuthProvider != "google.com" {
		t.Fatalf("auth_provider = %q", resp.User.AuthProvider)
	}
	if _, err := svc.Login(ctx, model.LoginRequest{Email: email, Password: "squatter-pw"}); err == nil {
		t.Fatal("old password still works after linking")
	}
	if me, err := svc.GetUser(ctx, resp.User.ID); err != nil || me.AuthProvider != "google.com" {
		t.Fatalf("/me: %v %+v", err, me)
	}

	if err := svc.DeleteAccount(ctx, resp.User.ID, "squatter-pw"); !errors.Is(err, ErrWrongPassword) {
		t.Fatalf("delete with old password: %v", err)
	}
	if err := svc.DeleteAccountWithToken(ctx, resp.User.ID, "owner"); err != nil {
		t.Fatalf("delete with fresh token: %v", err)
	}
	if _, err := repo.GetByFirebaseUID(ctx, "fblink-uid"); !errors.Is(err, repository.ErrNotFound) {
		t.Fatalf("account still there: %v", err)
	}
}
