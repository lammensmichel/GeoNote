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
// A campaign stopped or ended in the database (or whose note was hidden or
// deleted) disappears within this delay; one past its end date disappears at
// once (filtered on every request).
const sponsoredTTL = time.Minute

// sponsoredRetry: after a failed read, the next try comes this much later
// (not on every request, not a full TTL either).
const sponsoredRetry = 10 * time.Second

// sponsoredQueryTimeout bounds the read of the campaigns.
const sponsoredQueryTimeout = 3 * time.Second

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

	mu       sync.Mutex
	nextRead time.Time // zero = never read
	list     []repository.ActiveCampaign
	reading  bool
}

// active returns the cached campaigns, reading them again when they are too
// old. Only one request reads; the others meanwhile get the previous list
// instead of waiting. The read does not use the caller's cancellation: a
// client that leaves must not empty the list for the whole instance.
func (c *sponsoredCache) active(ctx context.Context, now time.Time) []repository.ActiveCampaign {
	c.mu.Lock()
	if c.reading || (!c.nextRead.IsZero() && now.Before(c.nextRead)) {
		list := c.list
		c.mu.Unlock()
		return list
	}
	c.reading = true
	c.mu.Unlock()

	rctx, cancel := context.WithTimeout(context.WithoutCancel(ctx), sponsoredQueryTimeout)
	list, err := c.src.ListActive(rctx)
	cancel()

	c.mu.Lock()
	defer c.mu.Unlock()
	c.reading = false
	if err != nil {
		log.Printf("[sponsored] lecture des campagnes echouee: %v", err)
		// Keep the previous list (its end dates are still checked on each
		// request) and try again soon.
		c.nextRead = now.Add(sponsoredRetry)
		return c.list
	}
	c.list, c.nextRead = list, now.Add(sponsoredTTL)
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
	live, organic := splitSponsored(notes, campaigns, now)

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

// splitSponsored returns the campaigns still running at now, and notes
// without the notes of those campaigns.
func splitSponsored(notes []model.Message, campaigns []repository.ActiveCampaign, now time.Time) ([]repository.ActiveCampaign, []model.Message) {
	live := make([]repository.ActiveCampaign, 0, len(campaigns))
	sponsoredNote := make(map[string]bool, len(campaigns))
	for _, c := range campaigns {
		if !c.EndsAt.After(now) || (c.Message.ExpiresAt != nil && !c.Message.ExpiresAt.After(now)) {
			continue
		}
		live = append(live, c)
		sponsoredNote[c.Message.ID] = true
	}
	if len(sponsoredNote) == 0 {
		return live, notes
	}
	organic := make([]model.Message, 0, len(notes))
	for _, m := range notes {
		if !sponsoredNote[m.ID] {
			organic = append(organic, m)
		}
	}
	return live, organic
}

// removeSponsored drops the notes of running campaigns without inserting
// any ad (hashtag search): an ad is never shown unlabeled.
func removeSponsored(notes []model.Message, campaigns []repository.ActiveCampaign, now time.Time) []model.Message {
	_, organic := splitSponsored(notes, campaigns, now)
	return organic
}

// BlockedAuthorSource tells which of some users blocked userID or were
// blocked by userID (repository.BlockRepo).
type BlockedAuthorSource interface {
	BlockedAmong(ctx context.Context, userID string, others []string) (map[string]bool, error)
}

// WithBlocks keeps the ads of a user blocked by the caller, or who blocked
// the caller, out of GetNearby (ticket #5): the ordinary notes of such a user
// are already hidden by the SQL, the ads come from the shared campaign list.
func (s *MessageService) WithBlocks(b BlockedAuthorSource) *MessageService {
	s.blocks = b
	return s
}

// withoutBlockedAuthors returns the campaigns whose author the caller may
// see. Only the running campaigns whose zone contains the caller are checked,
// so a signed-out caller or a place without ads costs no query. If the check
// fails, no ad is shown for this request (never one from a blocked author).
func (s *MessageService) withoutBlockedAuthors(ctx context.Context, campaigns []repository.ActiveCampaign, q model.NearbyQuery, now time.Time) []repository.ActiveCampaign {
	if s.blocks == nil || q.UserID == "" {
		return campaigns
	}
	live, _ := splitSponsored(nil, campaigns, now)
	var authors []string
	seen := make(map[string]bool)
	for _, c := range live {
		if seen[c.Message.UserID] || c.Message.UserID == q.UserID {
			continue
		}
		if geo.DistanceMeters(q.Latitude, q.Longitude, c.Message.Latitude, c.Message.Longitude) > float64(c.RadiusMeters) {
			continue
		}
		seen[c.Message.UserID] = true
		authors = append(authors, c.Message.UserID)
	}
	if len(authors) == 0 {
		return campaigns
	}
	blocked, err := s.blocks.BlockedAmong(ctx, q.UserID, authors)
	if err != nil {
		log.Printf("[sponsored] lecture des blocages echouee: %v", err)
		return nil
	}
	if len(blocked) == 0 {
		return campaigns
	}
	out := make([]repository.ActiveCampaign, 0, len(campaigns))
	for _, c := range campaigns {
		if !blocked[c.Message.UserID] {
			out = append(out, c)
		}
	}
	return out
}
