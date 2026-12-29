package repository

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestUserRepoRules runs against a real PostgreSQL + PostGIS database with
// every migration applied (skipped unless GEONOTE_POSTGIS_TEST_URL is set).
// WARNING: the test creates and deletes rows; never point it at production.
func TestUserRepoRules(t *testing.T) {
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
	repo := NewUserRepo(pool)

	const (
		id      = "d0000000-0000-0000-0000-0000000a11e5"
		missing = "d0000000-0000-0000-0000-0000000a11e6"
	)
	cleanup := func() { pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, id) } //nolint:errcheck
	cleanup()
	t.Cleanup(cleanup)
	if _, err := pool.Exec(ctx,
		`INSERT INTO users (id, username, email, password_hash) VALUES ($1, 'rules_user', 'rules_user@example.invalid', 'x')`,
		id); err != nil {
		t.Fatal(err)
	}

	accepted := func() bool {
		t.Helper()
		ok, err := repo.HasAcceptedRules(ctx, id)
		if err != nil {
			t.Fatal(err)
		}
		return ok
	}

	// A new account has not accepted the rules; every read says so.
	if accepted() {
		t.Fatal("nouveau compte : regles pas encore acceptees")
	}
	u, err := repo.GetByID(ctx, id)
	if err != nil || u.RulesAccepted {
		t.Fatalf("GetByID : %+v, %v", u, err)
	}

	if err := repo.AcceptRules(ctx, id); err != nil {
		t.Fatal(err)
	}
	if !accepted() {
		t.Fatal("regles acceptees : HasAcceptedRules doit etre vrai")
	}
	for name, get := range map[string]func() (*model.User, error){
		"GetByID":    func() (*model.User, error) { return repo.GetByID(ctx, id) },
		"GetByEmail": func() (*model.User, error) { return repo.GetByEmail(ctx, "rules_user@example.invalid") },
	} {
		u, err := get()
		if err != nil || !u.RulesAccepted {
			t.Fatalf("%s : %+v, %v", name, u, err)
		}
	}

	// Accepting again keeps the first date.
	var first, second time.Time
	pool.QueryRow(ctx, `SELECT rules_accepted_at FROM users WHERE id = $1`, id).Scan(&first) //nolint:errcheck
	if err := repo.AcceptRules(ctx, id); err != nil {
		t.Fatal(err)
	}
	pool.QueryRow(ctx, `SELECT rules_accepted_at FROM users WHERE id = $1`, id).Scan(&second) //nolint:errcheck
	if !first.Equal(second) {
		t.Fatalf("date changee : %v puis %v", first, second)
	}

	// Rules accepted in an older version are no longer accepted.
	if _, err := pool.Exec(ctx, `UPDATE users SET rules_version = 'ancienne' WHERE id = $1`, id); err != nil {
		t.Fatal(err)
	}
	if accepted() {
		t.Fatal("ancienne version : il faut accepter de nouveau")
	}
	if err := repo.AcceptRules(ctx, id); err != nil {
		t.Fatal(err)
	}
	pool.QueryRow(ctx, `SELECT rules_accepted_at FROM users WHERE id = $1`, id).Scan(&second) //nolint:errcheck
	if !accepted() || second.Before(first) {
		t.Fatal("nouvelle acceptation : version et date mises a jour")
	}

	// Unknown user.
	if ok, err := repo.HasAcceptedRules(ctx, missing); ok || err != nil {
		t.Fatalf("inconnu : %v, %v", ok, err)
	}
	if err := repo.AcceptRules(ctx, missing); !errors.Is(err, ErrNotFound) {
		t.Fatalf("inconnu : %v, attendu ErrNotFound", err)
	}
}
