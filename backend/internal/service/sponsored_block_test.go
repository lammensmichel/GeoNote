package service

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

type fakeBlocks struct {
	blocked map[string]bool
	err     error
	calls   int
	asked   []string
}

func (f *fakeBlocks) BlockedAmong(_ context.Context, _ string, others []string) (map[string]bool, error) {
	f.calls++
	f.asked = others
	if f.err != nil {
		return nil, f.err
	}
	out := make(map[string]bool)
	for _, o := range others {
		if f.blocked[o] {
			out[o] = true
		}
	}
	return out, nil
}

func authoredCampaign(id, author string, northKm float64, radius int, endsAt time.Time) repository.ActiveCampaign {
	c := campaign(id, northKm, radius, endsAt)
	c.Message.UserID = author
	return c
}

func campaignIDs(cs []repository.ActiveCampaign) []string {
	var ids []string
	for _, c := range cs {
		ids = append(ids, c.ID)
	}
	return ids
}

func TestWithoutBlockedAuthorsDropsBlocked(t *testing.T) {
	now := time.Now()
	later := now.Add(time.Hour)
	camps := []repository.ActiveCampaign{
		authoredCampaign("a", "shop-a", 0.1, 1000, later),
		authoredCampaign("b", "shop-b", 0.2, 1000, later),
	}
	f := &fakeBlocks{blocked: map[string]bool{"shop-b": true}}
	s := (&MessageService{}).WithBlocks(f)
	q := model.NearbyQuery{Latitude: testLat, Longitude: testLng, UserID: "me"}

	got := campaignIDs(s.withoutBlockedAuthors(context.Background(), camps, q, now))
	if len(got) != 1 || got[0] != "a" {
		t.Fatalf("campagnes gardees = %v, attendu [a]", got)
	}
}

func TestWithoutBlockedAuthorsNoQueryWhenNotNeeded(t *testing.T) {
	now := time.Now()
	later := now.Add(time.Hour)
	far := []repository.ActiveCampaign{authoredCampaign("far", "shop", 5, 1000, later)}
	ended := []repository.ActiveCampaign{authoredCampaign("old", "shop", 0.1, 1000, now.Add(-time.Minute))}
	mine := []repository.ActiveCampaign{authoredCampaign("mine", "me", 0.1, 1000, later)}

	cases := []struct {
		name  string
		camps []repository.ActiveCampaign
		user  string
	}{
		{"non connecte", []repository.ActiveCampaign{authoredCampaign("a", "shop", 0.1, 1000, later)}, ""},
		{"hors zone", far, "me"},
		{"terminee", ended, "me"},
		{"propre note", mine, "me"},
	}
	for _, tc := range cases {
		f := &fakeBlocks{blocked: map[string]bool{"shop": true}}
		s := (&MessageService{}).WithBlocks(f)
		q := model.NearbyQuery{Latitude: testLat, Longitude: testLng, UserID: tc.user}
		got := s.withoutBlockedAuthors(context.Background(), tc.camps, q, now)
		if f.calls != 0 {
			t.Errorf("%s: %d requete(s), attendu 0", tc.name, f.calls)
		}
		if len(got) != len(tc.camps) {
			t.Errorf("%s: %d campagnes gardees, attendu %d", tc.name, len(got), len(tc.camps))
		}
	}
}

func TestWithoutBlockedAuthorsAsksEachAuthorOnce(t *testing.T) {
	now := time.Now()
	later := now.Add(time.Hour)
	camps := []repository.ActiveCampaign{
		authoredCampaign("a", "shop", 0.1, 1000, later),
		authoredCampaign("b", "shop", 0.2, 1000, later),
	}
	f := &fakeBlocks{}
	s := (&MessageService{}).WithBlocks(f)
	q := model.NearbyQuery{Latitude: testLat, Longitude: testLng, UserID: "me"}
	got := s.withoutBlockedAuthors(context.Background(), camps, q, now)
	if len(f.asked) != 1 || len(got) != 2 {
		t.Fatalf("auteurs demandes = %v, campagnes gardees = %d", f.asked, len(got))
	}
}

func TestWithoutBlockedAuthorsErrorShowsNoAd(t *testing.T) {
	now := time.Now()
	camps := []repository.ActiveCampaign{authoredCampaign("a", "shop", 0.1, 1000, now.Add(time.Hour))}
	s := (&MessageService{}).WithBlocks(&fakeBlocks{err: errors.New("db down")})
	q := model.NearbyQuery{Latitude: testLat, Longitude: testLng, UserID: "me"}
	if got := s.withoutBlockedAuthors(context.Background(), camps, q, now); len(got) != 0 {
		t.Fatalf("%d campagnes gardees apres erreur, attendu 0", len(got))
	}
}

// The unlabeled copy of a campaign note is removed even when its ad is not
// shown to the caller (author blocked).
func TestBlockedAdStillRemovesUnlabeledCopy(t *testing.T) {
	now := time.Now()
	camps := []repository.ActiveCampaign{authoredCampaign("a", "shop", 0.1, 1000, now.Add(time.Hour))}
	notes := append(organicNotes(7), camps[0].Message)

	s := (&MessageService{}).WithBlocks(&fakeBlocks{blocked: map[string]bool{"shop": true}})
	q := model.NearbyQuery{Latitude: testLat, Longitude: testLng, UserID: "me"}
	notes = removeSponsored(notes, camps, now)
	shown := s.withoutBlockedAuthors(context.Background(), camps, q, now)
	for _, m := range notes {
		if m.ID == camps[0].Message.ID {
			t.Fatal("la note de la campagne reste sans etiquette")
		}
	}
	if len(shown) != 0 {
		t.Fatal("la pub d'un auteur bloque est gardee")
	}
}
