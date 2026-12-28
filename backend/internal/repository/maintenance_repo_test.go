package repository

import (
	"context"
	"errors"
	"fmt"
	"net"
	"os"
	"strings"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"
)

func TestErrorCodeAndPublicError(t *testing.T) {
	for _, c := range []struct {
		err  error
		code string
		text string
	}{
		{nil, "", ""},
		{fmt.Errorf("lot: %w", &pgconn.PgError{Code: "23503", Detail: "Key (id)=(x)"}), "23503", "SQLSTATE 23503"},
		{context.DeadlineExceeded, "timeout", "delai"},
		{context.Canceled, "canceled", "interrompu"},
		{errors.New("days = 3 : au moins 30 jours"), "other", "erreur inattendue"},
		{fmt.Errorf("x: %w", &pgconn.ConnectError{}), "connect", "connexion a la base impossible"},
		{&net.OpError{Op: "read", Err: errors.New("reset by 10.0.0.1")}, "network", "connexion a la base perdue"},
	} {
		if got := ErrorCode(c.err); got != c.code {
			t.Errorf("ErrorCode(%v) = %q, attendu %q", c.err, got, c.code)
		}
		pub := PublicError(c.err)
		if c.err == nil {
			if pub != nil {
				t.Errorf("PublicError(nil) = %v", pub)
			}
			continue
		}
		if !strings.Contains(pub.Error(), c.text) || strings.Contains(pub.Error(), "Key") || strings.Contains(pub.Error(), "30 jours") {
			t.Errorf("PublicError(%v) = %q", c.err, pub)
		}
	}
}

// TestClaimAndFinishRun runs against a real PostgreSQL + PostGIS database
// with every migration applied (skipped unless GEONOTE_POSTGIS_TEST_URL is
// set). It uses its own run name, never the production one.
func TestClaimAndFinishRun(t *testing.T) {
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
	name := fmt.Sprintf("test_claim_%d", time.Now().UnixNano())
	defer pool.Exec(ctx, `DELETE FROM maintenance_runs WHERE name = $1`, name)

	day := 24 * time.Hour
	if ok, err := ClaimRun(ctx, pool, name, day); err != nil || !ok {
		t.Fatalf("premier passage : %v, %v", ok, err)
	}
	if ok, err := ClaimRun(ctx, pool, name, day); err != nil || ok {
		t.Fatalf("deuxieme passage dans les 24 h reserve : %v, %v", ok, err)
	}

	// Une autre instance tient le verrou : rien n'est reserve, meme si du.
	tx, err := pool.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock($1)`, maintenanceLockKey); err != nil {
		t.Fatal(err)
	}
	if ok, err := ClaimRun(ctx, pool, name, 0); err != nil || ok {
		t.Fatalf("reserve malgre le verrou : %v, %v", ok, err)
	}
	_ = tx.Rollback(ctx)

	if err := FinishRun(ctx, pool, name, day, 42, ""); err != nil {
		t.Fatal(err)
	}
	_, finished, count, code, err := LastRun(ctx, pool, name)
	if err != nil || finished == nil || count != 42 || code != nil {
		t.Fatalf("trace = %v %d %v (%v)", finished, count, code, err)
	}
	if ok, _ := ClaimRun(ctx, pool, name, day); ok {
		t.Fatal("reserve apres un passage reussi")
	}

	// Un echec est retente apres environ 1 h, pas 24 h.
	if err := FinishRun(ctx, pool, name, day, 7, "40P01"); err != nil {
		t.Fatal(err)
	}
	started, _, count, code, err := LastRun(ctx, pool, name)
	if err != nil || count != 7 || code == nil || *code != "40P01" {
		t.Fatalf("trace d'echec = %d %v (%v)", count, code, err)
	}
	if age := time.Since(started); age < 22*time.Hour || age > 24*time.Hour {
		t.Fatalf("started_at recule de %v, attendu ~23 h", age)
	}
	if ok, _ := ClaimRun(ctx, pool, name, day); ok {
		t.Fatal("retente tout de suite apres un echec")
	}
	if ok, err := ClaimRun(ctx, pool, name, 23*time.Hour-time.Minute); err != nil || !ok {
		t.Fatalf("pas retente apres l'heure d'attente : %v, %v", ok, err)
	}
}
