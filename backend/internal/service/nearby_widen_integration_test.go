package service

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// TestGetNearbyWidens runs against a real PostgreSQL + PostGIS database with
// every migration applied (skipped unless GEONOTE_POSTGIS_TEST_URL is set).
// Never point it at production.
func TestGetNearbyWidens(t *testing.T) {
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

	var userID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('widen@example.test', 'widen_test', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)

	// In the Atlantic, far from any other test data.
	const lat, lng = 30.0, -40.0
	// insert adds n public notes about km kilometers north of the center.
	insert := func(n int, km float64) {
		t.Helper()
		if _, err := pool.Exec(ctx, `INSERT INTO messages (user_id, content, location, visibility)
			SELECT $1::uuid, 'note', ST_SetSRID(ST_MakePoint($2::float8, $3::float8), 4326), 'public'
			FROM generate_series(1, $4::int)`, userID, lng, lat+km/111.0, n); err != nil {
			t.Fatal(err)
		}
	}
	svc := NewMessageService(repository.NewMessageRepo(pool), nil, nil, cache.NewRedisCache(nil, 0), nil)
	check := func(widen bool, wantNotes, wantRadius int) {
		t.Helper()
		msgs, radius, err := svc.GetNearby(ctx, model.NearbyQuery{
			Latitude: lat, Longitude: lng, Radius: 1000, Limit: 50, Widen: widen,
		})
		if err != nil {
			t.Fatal(err)
		}
		if len(msgs) != wantNotes || radius != wantRadius {
			t.Fatalf("widen=%v : %d notes a %d m, attendu %d a %d m", widen, len(msgs), radius, wantNotes, wantRadius)
		}
	}

	check(true, 0, 20000)
	insert(2, 0.5)
	insert(2, 15)
	insert(1, 30) // never reached
	check(false, 2, 1000)
	check(true, 4, 20000)
	insert(3, 3)
	check(true, 5, 5000)
	insert(3, 0.2)
	check(true, 5, 1000)
}
