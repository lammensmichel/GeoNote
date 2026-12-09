package service

import (
	"context"
	"log"
	"math/rand"
	"sync"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/geo"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// sponsoredEvery: at most one sponsored note per group of this many notes.
// One comes after each run of sponsoredEvery-1 ordinary notes, so a list with
// fewer ordinary notes than that shows no ad at all.
const sponsoredEvery = 8

// sponsoredTTL is how long an instance reuses the list of active campaigns.
// A campaign stopped or ended in the database disappears within this delay;
// one past its end date disappears at once (filtered on every request).
const sponsoredTTL = time.Minute

// ActiveCampaignSource lists the campaigns to show (repository.SponsoredRepo).
type ActiveCampaignSource interface {
	ListActive(ctx context.Context) ([]repository.ActiveCampaign, error)
}

// sponsoredCache keeps the active campaigns in memory, per API instance: one
// small query per minute instead of one per map load, and nothing in Redis,
// so the grid cache never holds an ad. On error (for example table not yet
// created in production) the list is empty and the query is retried after
// the same delay, without failing the map.
type sponsoredCache struct {
	src ActiveCampaignSource

	mu        sync.Mutex
	fetchedAt time.Time
	list      []repository.ActiveCampaign
}

func (c *sponsoredCache) active(ctx context.Context, now time.Time) []repository.ActiveCampaign {
	c.mu.Lock()
	defer c.mu.Unlock()
	if !c.fetchedAt.IsZero() && now.Sub(c.fetchedAt) < sponsoredTTL {
		return c.list
	}
	list, err := c.src.ListActive(ctx)
	if err != nil {
		log.Printf("[sponsored] lecture des campagnes echouee: %v", err)
		list = nil
	}
	c.list, c.fetchedAt = list, now
	return list
}

// EnableSponsored turns on sponsored notes in GetNearby, read from src.
// Without it (tests, tools) GetNearby returns only ordinary notes.
func (s *MessageService) EnableSponsored(src ActiveCampaignSource) {
	s.sponsored = &sponsoredCache{src: src}
}

// addSponsored applies the campaigns to an already ranked list of notes:
//   - a note under an active campaign never shows as an ordinary note (an ad
//     must always be labeled), even outside the campaign zone;
//   - then the campaigns whose zone contains the user are inserted, in random
//     order, one after each sponsoredEvery-1 ordinary notes.
//
// Campaigns past their end date or whose note expired are skipped, so a list
// cached up to a minute never shows an ended one.
func addSponsored(notes []model.Message, campaigns []repository.ActiveCampaign, lat, lng float64, now time.Time, rng *rand.Rand) []model.Message {
	if len(campaigns) == 0 {
		return notes
	}
	live := make([]repository.ActiveCampaign, 0, len(campaigns))
	sponsoredNote := make(map[string]bool, len(campaigns))
	for _, c := range campaigns {
		if !c.EndsAt.After(now) || (c.Message.ExpiresAt != nil && !c.Message.ExpiresAt.After(now)) {
			continue
		}
		live = append(live, c)
		sponsoredNote[c.Message.ID] = true
	}

	organic := make([]model.Message, 0, len(notes))
	for _, m := range notes {
		if !sponsoredNote[m.ID] {
			organic = append(organic, m)
		}
	}

	slots := len(organic) / (sponsoredEvery - 1)
	if slots == 0 {
		return organic
	}

	// Campaigns reaching the user, one per note.
	var ads []model.Message
	seen := make(map[string]bool)
	for _, i := range rng.Perm(len(live)) {
		c := live[i]
		if seen[c.Message.ID] {
			continue
		}
		d := geo.DistanceMeters(lat, lng, c.Message.Latitude, c.Message.Longitude)
		if d > float64(c.RadiusMeters) {
			continue
		}
		seen[c.Message.ID] = true
		ad := c.Message
		ad.Distance = &d
		ad.IsSponsored = true
		ad.AdvertiserName = c.AdvertiserName
		ad.CampaignID = c.ID
		ads = append(ads, ad)
		if len(ads) == slots {
			break
		}
	}
	if len(ads) == 0 {
		return organic
	}

	out := make([]model.Message, 0, len(organic)+len(ads))
	for i, m := range organic {
		out = append(out, m)
		if (i+1)%(sponsoredEvery-1) == 0 && len(ads) > 0 {
			out = append(out, ads[0])
			ads = ads[1:]
		}
	}
	return out
}
