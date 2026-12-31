package service

import (
	"context"
	"errors"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

type fakeModStore struct {
	reports []model.AdminReport
	place   *repository.MessagePlace
	places  []repository.MessagePlace
	err     error
	actions []string
}

func (f *fakeModStore) OpenReports(context.Context, int) ([]model.AdminReport, error) {
	return f.reports, f.err
}

func (f *fakeModStore) Moderate(_ context.Context, id, action string) (*repository.MessagePlace, error) {
	f.actions = append(f.actions, id+":"+action)
	return f.place, f.err
}

func (f *fakeModStore) BanAuthor(_ context.Context, id string) ([]repository.MessagePlace, error) {
	f.actions = append(f.actions, id+":ban")
	return f.places, f.err
}

type countZones struct{ bumps int }

func (z *countZones) Bump(context.Context, float64, float64) error { z.bumps++; return nil }
func (z *countZones) Version(context.Context, float64, float64, int) (int64, error) {
	return 0, nil
}

func TestOpenReportsUrgentFirst(t *testing.T) {
	store := &fakeModStore{reports: []model.AdminReport{
		{MessageID: "spam", Content: "Promo !", Reasons: map[string]int{"spam": 2}},
		{MessageID: "harass", Content: "bof", Reasons: map[string]int{"harassment": 1}},
		{MessageID: "other", Content: "rien", Reasons: map[string]int{"other": 1}},
		{MessageID: "old-insult", Content: "quel connard", Reasons: map[string]int{"other": 1}},
	}}
	got, err := NewAdminModerationService(store, nil, nil).OpenReports(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	want := []string{"harass", "old-insult", "spam", "other"} // stable inside each group
	for i, id := range want {
		if got[i].MessageID != id {
			t.Fatalf("order = %v, want %v", ids(got), want)
		}
		if got[i].Urgent != (i < 2) {
			t.Fatalf("%s urgent = %v", id, got[i].Urgent)
		}
	}
}

func ids(rs []model.AdminReport) []string {
	out := make([]string, len(rs))
	for i, r := range rs {
		out[i] = r.MessageID
	}
	return out
}

func TestModerateBumpsPublicZone(t *testing.T) {
	zones := &countZones{}
	store := &fakeModStore{place: &repository.MessagePlace{Latitude: 50.85, Longitude: 4.35, Visibility: "public"}}
	svc := NewAdminModerationService(store, nil, zones)
	if err := svc.Moderate(context.Background(), "id1", model.ModerationHide); err != nil {
		t.Fatal(err)
	}
	if zones.bumps != 1 || len(store.actions) != 1 || store.actions[0] != "id1:hide" {
		t.Fatalf("bumps=%d actions=%v", zones.bumps, store.actions)
	}
	store.place.Visibility = "private" // no map shows it: nothing to bump
	if err := svc.Moderate(context.Background(), "id1", model.ModerationKeep); err != nil {
		t.Fatal(err)
	}
	if zones.bumps != 1 {
		t.Fatalf("private note bumped the zone")
	}
}

func TestModerateNotFound(t *testing.T) {
	zones := &countZones{}
	store := &fakeModStore{err: repository.ErrNotFound}
	err := NewAdminModerationService(store, nil, zones).Moderate(context.Background(), "x", model.ModerationDelete)
	if !errors.Is(err, repository.ErrNotFound) || zones.bumps != 0 {
		t.Fatalf("err=%v bumps=%d", err, zones.bumps)
	}
}

func TestOpenReportsKeepsUrgentBeyondTheLimit(t *testing.T) {
	store := &fakeModStore{}
	for i := 0; i < MaxAdminReports+20; i++ {
		store.reports = append(store.reports, model.AdminReport{MessageID: "n", Content: "rien", Reasons: map[string]int{"other": 1}})
	}
	store.reports = append(store.reports, model.AdminReport{MessageID: "old", Content: "connard", Reasons: map[string]int{"other": 1}})
	got, err := NewAdminModerationService(store, nil, nil).OpenReports(context.Background())
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != MaxAdminReports || got[0].MessageID != "old" {
		t.Fatalf("len=%d first=%s", len(got), got[0].MessageID)
	}
}
