package repository

import (
	"context"
	"errors"
	"math"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
)

// TestMessageRepoDeleteReturnsLocation runs against a real PostgreSQL + PostGIS
// database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
func TestMessageRepoDeleteReturnsLocation(t *testing.T) {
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

	var userID, otherID, msgID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('zone-owner@example.test', 'zone_owner', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('zone-other@example.test', 'zone_other', 'x') RETURNING id`).Scan(&otherID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, otherID)
	if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility)
		VALUES ($1, 'test', ST_SetSRID(ST_MakePoint(4.3525, 50.8467), 4326), 'public') RETURNING id`,
		userID).Scan(&msgID); err != nil {
		t.Fatal(err)
	}

	repo := NewMessageRepo(pool)
	if _, err := repo.Delete(ctx, msgID, otherID); !errors.Is(err, ErrNotFound) {
		t.Fatalf("un autre utilisateur a pu supprimer le message: %v", err)
	}
	d, err := repo.Delete(ctx, msgID, userID)
	if err != nil {
		t.Fatal(err)
	}
	if math.Abs(d.Latitude-50.8467) > 1e-9 || math.Abs(d.Longitude-4.3525) > 1e-9 {
		t.Fatalf("position renvoyee inattendue: %+v", d)
	}
	if d.Visibility != "public" || d.ScheduledAt != nil {
		t.Fatalf("champs renvoyes inattendus: %+v", d)
	}
	if _, err := repo.Delete(ctx, msgID, userID); !errors.Is(err, ErrNotFound) {
		t.Fatalf("double suppression: %v", err)
	}
}
