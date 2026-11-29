package zonewatch

import (
	"context"
	"os"
	"testing"

	"github.com/redis/go-redis/v9"
)

// Grand-Place de Bruxelles et un point a ~50 km (Gand).
const (
	bxLat, bxLng     = 50.8467, 4.3525
	gentLat, gentLng = 51.0543, 3.7174
)

func TestCellsCoverRadius(t *testing.T) {
	cells := Cells(bxLat, bxLng, 1000)
	if len(cells) < 4 || len(cells) > 16 {
		t.Fatalf("nombre de cases inattendu pour 1 km: %d", len(cells))
	}
	// Un point a ~900 m au nord-est doit etre couvert.
	target := CellOf(bxLat+0.008, bxLng+0.012)
	found := false
	for _, c := range cells {
		if c == target {
			found = true
		}
	}
	if !found {
		t.Fatalf("case %v absente de %v", target, cells)
	}
}

func TestCellsRadiusIsCapped(t *testing.T) {
	if a, b := len(Cells(bxLat, bxLng, 1_000_000)), len(Cells(bxLat, bxLng, MaxRadius)); a != b {
		t.Fatalf("rayon non borne: %d cases au lieu de %d", a, b)
	}
	if n := len(Cells(89.99, 0, MaxRadius)); n > maxCellsAx*maxCellsAx {
		t.Fatalf("trop de cases pres du pole: %d", n)
	}
}

func testStore(t *testing.T, s Store) {
	ctx := context.Background()
	v0, err := s.Version(ctx, bxLat, bxLng, 1000)
	if err != nil {
		t.Fatal(err)
	}
	// Un message a Gand ne change pas la version de Bruxelles.
	if err := s.Bump(ctx, gentLat, gentLng); err != nil {
		t.Fatal(err)
	}
	if v, _ := s.Version(ctx, bxLat, bxLng, 1000); v != v0 {
		t.Fatalf("un message lointain a change la zone: %d -> %d", v0, v)
	}
	// Un message a 300 m change la version.
	if err := s.Bump(ctx, bxLat+0.002, bxLng+0.002); err != nil {
		t.Fatal(err)
	}
	v1, _ := s.Version(ctx, bxLat, bxLng, 1000)
	if v1 == v0 {
		t.Fatal("un message proche n'a pas change la zone")
	}
	if v, _ := s.Version(ctx, bxLat, bxLng, 1000); v != v1 {
		t.Fatalf("version instable sans changement: %d puis %d", v1, v)
	}
}

func TestMemoryStore(t *testing.T) { testStore(t, NewMemory()) }

func TestRedisStore(t *testing.T) {
	addr := os.Getenv("TEST_REDIS_ADDR")
	if addr == "" {
		t.Skip("TEST_REDIS_ADDR non defini")
	}
	client := redis.NewClient(&redis.Options{Addr: addr, DB: 9})
	defer client.Close()
	ctx := context.Background()
	if err := client.FlushDB(ctx).Err(); err != nil {
		t.Skipf("Redis indisponible: %v", err)
	}
	testStore(t, New(client))
	ttl := client.TTL(ctx, CellOf(bxLat+0.002, bxLng+0.002).key()).Val()
	if ttl <= 0 || ttl > keyTTL {
		t.Fatalf("TTL inattendu: %v", ttl)
	}
}
