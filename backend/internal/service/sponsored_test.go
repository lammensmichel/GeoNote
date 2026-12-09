package service

import (
	"context"
	"errors"
	"fmt"
	"math/rand"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

const testLat, testLng = 50.8467, 4.3525 // Grand-Place, Bruxelles

func organicNotes(n int) []model.Message {
	out := make([]model.Message, n)
	for i := range out {
		out[i] = model.Message{ID: fmt.Sprintf("note-%d", i), MessageType: "standard"}
	}
	return out
}

// campaign returns an active campaign whose note sits about northKm north of
// the test point, with the given zone radius.
func campaign(id string, northKm float64, radius int, endsAt time.Time) repository.ActiveCampaign {
	return repository.ActiveCampaign{
		ID:             id,
		AdvertiserName: "Shop " + id,
		RadiusMeters:   radius,
		EndsAt:         endsAt,
		Message: model.Message{
			ID: "ad-" + id, MessageType: "standard",
			Latitude: testLat + northKm/111.0, Longitude: testLng,
		},
	}
}

func sponsoredIndexes(msgs []model.Message) []int {
	var idx []int
	for i, m := range msgs {
		if m.IsSponsored {
			idx = append(idx, i)
		}
	}
	return idx
}

func TestAddSponsoredOnePerEight(t *testing.T) {
	now := time.Now()
	later := now.Add(time.Hour)
	camps := []repository.ActiveCampaign{
		campaign("a", 0.1, 1000, later),
		campaign("b", 0.2, 1000, later),
		campaign("c", 0.3, 1000, later),
	}
	rng := rand.New(rand.NewSource(1))

	cases := []struct {
		organic int
		want    []int
	}{
		{0, nil},
		{6, nil},           // fewer than 7 ordinary notes: no ad
		{7, []int{7}},      // 7 notes + 1 ad = 1 in 8
		{13, []int{7}},     // second slot needs 14 notes
		{14, []int{7, 15}}, // two full groups
		{50, []int{7, 15, 23}},
	}
	for _, tc := range cases {
		got := addSponsored(organicNotes(tc.organic), camps, testLat, testLng, now, rng)
		idx := sponsoredIndexes(got)
		if fmt.Sprint(idx) != fmt.Sprint(tc.want) {
			t.Errorf("%d notes: ads at %v, want %v", tc.organic, idx, tc.want)
		}
		if len(got) != tc.organic+len(idx) {
			t.Errorf("%d notes: %d results, an ordinary note was lost", tc.organic, len(got))
		}
	}
}

func TestAddSponsoredFields(t *testing.T) {
	now := time.Now()
	camps := []repository.ActiveCampaign{campaign("a", 0.5, 1000, now.Add(time.Hour))}
	got := addSponsored(organicNotes(7), camps, testLat, testLng, now, rand.New(rand.NewSource(1)))
	ad := got[7]
	if !ad.IsSponsored || ad.AdvertiserName != "Shop a" || ad.CampaignID != "a" || ad.ID != "ad-a" {
		t.Fatalf("ad fields: %+v", ad)
	}
	if ad.Distance == nil || *ad.Distance < 450 || *ad.Distance > 550 {
		t.Fatalf("distance = %v, want about 500 m", ad.Distance)
	}
	for _, m := range got[:7] {
		if m.IsSponsored || m.AdvertiserName != "" || m.CampaignID != "" {
			t.Fatalf("ordinary note marked as ad: %+v", m)
		}
	}
	// The cached campaign must not be changed by the request.
	if camps[0].Message.IsSponsored || camps[0].Message.Distance != nil {
		t.Fatal("cached campaign modified")
	}
}

func TestAddSponsoredSkipsOutOfZoneAndEnded(t *testing.T) {
	now := time.Now()
	past := now.Add(-time.Second)
	expired := now.Add(-time.Minute)
	expiredNote := campaign("expired-note", 0.1, 1000, now.Add(time.Hour))
	expiredNote.Message.ExpiresAt = &expired
	camps := []repository.ActiveCampaign{
		campaign("far", 3, 1000, now.Add(time.Hour)), // user 3 km away, zone 1 km
		campaign("ended", 0.1, 1000, past),           // ended since the list was cached
		expiredNote,                                  // its note expired
	}
	got := addSponsored(organicNotes(20), camps, testLat, testLng, now, rand.New(rand.NewSource(1)))
	if idx := sponsoredIndexes(got); len(idx) != 0 {
		t.Fatalf("ads shown: %v", idx)
	}
	if len(got) != 20 {
		t.Fatalf("%d results, want 20", len(got))
	}

	// Same note 3 km away with a 5 km zone: shown.
	camps = []repository.ActiveCampaign{campaign("wide", 3, 5000, now.Add(time.Hour))}
	got = addSponsored(organicNotes(7), camps, testLat, testLng, now, rand.New(rand.NewSource(1)))
	if idx := sponsoredIndexes(got); fmt.Sprint(idx) != "[7]" {
		t.Fatalf("wide zone: ads at %v", idx)
	}
}

// A note under an active campaign never shows unlabeled, even when the user
// is outside the campaign zone (a widened search can reach it).
func TestAddSponsoredRemovesUnlabeledCopy(t *testing.T) {
	now := time.Now()
	camps := []repository.ActiveCampaign{campaign("a", 3, 1000, now.Add(time.Hour))}
	notes := organicNotes(8)
	notes[2].ID = "ad-a"
	got := addSponsored(notes, camps, testLat, testLng, now, rand.New(rand.NewSource(1)))
	for _, m := range got {
		if m.ID == "ad-a" {
			t.Fatalf("sponsored note shown (sponsored=%v) out of its zone", m.IsSponsored)
		}
	}
	if len(got) != 7 {
		t.Fatalf("%d results, want 7", len(got))
	}

	// In the zone: shown once, labeled, at the ad slot.
	camps = []repository.ActiveCampaign{campaign("a", 0.1, 1000, now.Add(time.Hour))}
	notes = organicNotes(8)
	notes[2].ID = "ad-a"
	got = addSponsored(notes, camps, testLat, testLng, now, rand.New(rand.NewSource(1)))
	count := 0
	for _, m := range got {
		if m.ID == "ad-a" {
			count++
			if !m.IsSponsored {
				t.Fatal("unlabeled copy kept")
			}
		}
	}
	if count != 1 || len(got) != 8 {
		t.Fatalf("ad-a shown %d times in %d results", count, len(got))
	}
}

func TestAddSponsoredOneAdPerNote(t *testing.T) {
	now := time.Now()
	a := campaign("a", 0.1, 1000, now.Add(time.Hour))
	b := campaign("b", 0.1, 1000, now.Add(time.Hour))
	b.Message.ID = a.Message.ID // two campaigns on the same note
	got := addSponsored(organicNotes(14), []repository.ActiveCampaign{a, b}, testLat, testLng, now, rand.New(rand.NewSource(1)))
	if idx := sponsoredIndexes(got); len(idx) != 1 {
		t.Fatalf("same note shown %d times", len(idx))
	}
}

type fakeCampaigns struct {
	calls int
	list  []repository.ActiveCampaign
	err   error
}

func (f *fakeCampaigns) ListActive(context.Context) ([]repository.ActiveCampaign, error) {
	f.calls++
	return f.list, f.err
}

func TestSponsoredCacheReadsOncePerTTL(t *testing.T) {
	src := &fakeCampaigns{list: []repository.ActiveCampaign{campaign("a", 0, 1000, time.Now().Add(time.Hour))}}
	c := &sponsoredCache{src: src}
	t0 := time.Now()
	for i := 0; i < 5; i++ {
		if got := c.active(context.Background(), t0.Add(time.Duration(i)*time.Second)); len(got) != 1 {
			t.Fatalf("got %d campaigns", len(got))
		}
	}
	if src.calls != 1 {
		t.Fatalf("%d reads within the TTL, want 1", src.calls)
	}
	c.active(context.Background(), t0.Add(sponsoredTTL))
	if src.calls != 2 {
		t.Fatalf("%d reads after the TTL, want 2", src.calls)
	}
}

// Before migration 015 reaches production the table is missing: the map must
// still work, and the failing query must not run on every request.
func TestSponsoredCacheErrorIsEmptyAndThrottled(t *testing.T) {
	src := &fakeCampaigns{err: errors.New(`relation "sponsored_campaigns" does not exist`)}
	c := &sponsoredCache{src: src}
	t0 := time.Now()
	if got := c.active(context.Background(), t0); got != nil {
		t.Fatalf("got %v on error", got)
	}
	c.active(context.Background(), t0.Add(time.Second))
	if src.calls != 1 {
		t.Fatalf("%d reads after an error, want 1 per TTL", src.calls)
	}
}

func TestSponsoredCacheRetriesSoonAndKeepsList(t *testing.T) {
	camp := campaign("a", 0, 1000, time.Now().Add(time.Hour))
	src := &fakeCampaigns{list: []repository.ActiveCampaign{camp}}
	c := &sponsoredCache{src: src}
	t0 := time.Now()
	c.active(context.Background(), t0)

	// The refresh fails: the previous list is kept, retried after sponsoredRetry.
	src.err, src.list = errors.New("timeout"), nil
	if got := c.active(context.Background(), t0.Add(sponsoredTTL)); len(got) != 1 {
		t.Fatalf("got %d campaigns after a failed refresh, want the previous 1", len(got))
	}
	c.active(context.Background(), t0.Add(sponsoredTTL+sponsoredRetry/2))
	if src.calls != 2 {
		t.Fatalf("%d reads, want 2 (no retry before sponsoredRetry)", src.calls)
	}
	src.err, src.list = nil, []repository.ActiveCampaign{camp, campaign("b", 0, 1000, time.Now().Add(time.Hour))}
	if got := c.active(context.Background(), t0.Add(sponsoredTTL+sponsoredRetry)); len(got) != 2 || src.calls != 3 {
		t.Fatalf("after retry: %d campaigns, %d reads", len(got), src.calls)
	}
}

// A client that leaves during the read must not cancel it for everyone.
func TestSponsoredCacheIgnoresCallerCancel(t *testing.T) {
	var sawErr error
	src := ctxCheckSource(func(ctx context.Context) { sawErr = ctx.Err() })
	c := &sponsoredCache{src: src}
	ctx, cancel := context.WithCancel(context.Background())
	cancel()
	c.active(ctx, time.Now())
	if sawErr != nil {
		t.Fatalf("read ran with a canceled context: %v", sawErr)
	}
}

type ctxCheckSource func(ctx context.Context)

func (f ctxCheckSource) ListActive(ctx context.Context) ([]repository.ActiveCampaign, error) {
	f(ctx)
	return nil, nil
}

func TestRemoveSponsoredForHashtagSearch(t *testing.T) {
	now := time.Now()
	camps := []repository.ActiveCampaign{campaign("a", 0.1, 1000, now.Add(time.Hour))}
	notes := organicNotes(10)
	notes[3].ID = "ad-a"
	got := removeSponsored(notes, camps, now)
	if len(got) != 9 || len(sponsoredIndexes(got)) != 0 {
		t.Fatalf("%d notes, ads at %v", len(got), sponsoredIndexes(got))
	}
	for _, m := range got {
		if m.ID == "ad-a" {
			t.Fatal("sponsored note kept unlabeled")
		}
	}
	// Ended campaign: its note is an ordinary note again.
	camps[0].EndsAt = now.Add(-time.Second)
	if got := removeSponsored(notes, camps, now); len(got) != 10 {
		t.Fatalf("%d notes, want 10", len(got))
	}
}
