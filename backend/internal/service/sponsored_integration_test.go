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

// TestSponsoredNearby runs against a real PostgreSQL + PostGIS database with
// every migration applied (skipped unless GEONOTE_POSTGIS_TEST_URL is set).
// Never point it at production.
func TestSponsoredNearby(t *testing.T) {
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

	var userID, advertiserID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('sponsored@example.test', 'sponsored_test', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)
	if err := pool.QueryRow(ctx, `INSERT INTO advertisers (name) VALUES ('Boulangerie Test')
		RETURNING id`).Scan(&advertiserID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM advertisers WHERE id = $1`, advertiserID)

	// In the Indian Ocean, far from any other test data.
	const lat, lng = -30.0, 70.0
	note := func(content, msgType, visibility string, northKm float64) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility, message_type)
			VALUES ($1, $2, ST_SetSRID(ST_MakePoint($3::float8, $4::float8), 4326), $5, $6) RETURNING id`,
			userID, content, lng, lat+northKm/111.0, visibility, msgType).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}
	campaignOn := func(messageID, status, starts, ends string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO sponsored_campaigns
			(advertiser_id, message_id, radius_meters, starts_at, ends_at, status)
			VALUES ($1, $2, 1000, NOW() + $3::interval, NOW() + $4::interval, $5) RETURNING id`,
			advertiserID, messageID, starts, ends, status).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}

	adNote := note("Croissants -20% ce matin", "standard", "public", 0.3)
	active := campaignOn(adNote, "active", "-1 hour", "1 day")
	// None of these may be shown.
	campaignOn(note("brouillon", "standard", "public", 0.3), "draft", "-1 hour", "1 day")
	campaignOn(note("en attente", "standard", "public", 0.3), "pending_review", "-1 hour", "1 day")
	campaignOn(note("terminee", "standard", "public", 0.3), "active", "-2 days", "-1 hour")
	campaignOn(note("pas commencee", "standard", "public", 0.3), "active", "1 hour", "1 day")
	campaignOn(note("secret", "mystery", "public", 0.3), "active", "-1 hour", "1 day")
	campaignOn(note("privee", "standard", "private", 0.3), "active", "-1 hour", "1 day")
	hidden := note("masquee", "standard", "public", 0.3)
	if _, err := pool.Exec(ctx, `UPDATE messages SET is_hidden = true WHERE id = $1`, hidden); err != nil {
		t.Fatal(err)
	}
	campaignOn(hidden, "active", "-1 hour", "1 day")

	list, err := repository.NewSponsoredRepo(pool).ListActive(ctx)
	if err != nil {
		t.Fatal(err)
	}
	var mine []repository.ActiveCampaign
	for _, c := range list {
		if c.Message.UserID == userID {
			mine = append(mine, c)
		}
	}
	if len(mine) != 1 || mine[0].ID != active || mine[0].AdvertiserName != "Boulangerie Test" ||
		mine[0].Message.ID != adNote || mine[0].RadiusMeters != 1000 {
		t.Fatalf("ListActive = %+v, want only campaign %s", mine, active)
	}

	nearby := func() []model.Message {
		t.Helper()
		svc := NewMessageService(repository.NewMessageRepo(pool), nil, nil, cache.NewRedisCache(nil, 0), nil)
		svc.EnableSponsored(repository.NewSponsoredRepo(pool))
		msgs, _, err := svc.GetNearby(ctx, model.NearbyQuery{Latitude: lat, Longitude: lng, Radius: 1000, Limit: 50})
		if err != nil {
			t.Fatal(err)
		}
		return msgs
	}
	count := func(msgs []model.Message) (ads, plain int) {
		for _, m := range msgs {
			if m.ID == adNote && m.IsSponsored {
				ads++
			} else if m.ID == adNote || m.IsSponsored {
				t.Fatalf("unexpected note %+v", m)
			} else {
				plain++
			}
		}
		return
	}

	// The test notes above are themselves ordinary notes nearby (5 of them
	// are public, visible standard notes besides the ad). Fewer than 7: no ad,
	// and the sponsored note is not shown unlabeled either.
	if ads, _ := count(nearby()); ads != 0 {
		t.Fatalf("%d ads with too few notes", ads)
	}
	for i := 0; i < 7; i++ {
		note("note ordinaire", "standard", "public", 0.1)
	}
	msgs := nearby()
	ads, plain := count(msgs)
	if ads != 1 || plain < 7 {
		t.Fatalf("%d ads, %d notes", ads, plain)
	}
	if !msgs[7].IsSponsored || msgs[7].AdvertiserName != "Boulangerie Test" || msgs[7].CampaignID != active {
		t.Fatalf("8th item = %+v, want the ad", msgs[7])
	}
}
