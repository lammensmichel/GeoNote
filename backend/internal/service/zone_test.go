package service

import (
	"context"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

func TestBumpZoneOnlyForPubliclyVisibleChanges(t *testing.T) {
	ctx := context.Background()
	mem := zonewatch.NewMemory()
	s := NewMessageService(nil, nil, nil, nil, mem)
	const lat, lng = 50.8467, 4.3525
	version := func() int64 {
		v, err := s.ZoneVersion(ctx, lat, lng, 1000)
		if err != nil {
			t.Fatal(err)
		}
		return v
	}
	future := time.Now().Add(time.Hour)
	past := time.Now().Add(-time.Hour)

	s.bumpZone(ctx, "private", nil, lat, lng)
	s.bumpZone(ctx, "friends", nil, lat, lng)
	s.bumpZone(ctx, "public", &future, lat, lng)
	if v := version(); v != 0 {
		t.Fatalf("un message prive ou une capsule cachee a change la zone (version %d)", v)
	}
	s.bumpZone(ctx, "public", nil, lat, lng)
	s.bumpZone(ctx, "public", &past, lat, lng)
	if v := version(); v != 2 {
		t.Fatalf("version = %d, attendu 2", v)
	}
}
