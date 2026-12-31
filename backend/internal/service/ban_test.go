package service

import (
	"context"
	"errors"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/firebaseauth"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// #89: a banned account cannot sign in, by password or by Google; the ban is
// only told after a correct password.
func TestLoginRefusesBannedAccount(t *testing.T) {
	svc, store := newFirebaseService(t, firebaseauth.Identity{UID: "g1", Email: "alice@example.com", EmailVerified: true})
	store.rows[0].user.Banned = true
	ctx := context.Background()

	_, err := svc.Login(ctx, model.LoginRequest{Email: "alice@example.com", Password: "password123"})
	if !errors.Is(err, ErrAccountBanned) {
		t.Fatalf("good password: got %v, want ErrAccountBanned", err)
	}
	_, err = svc.Login(ctx, model.LoginRequest{Email: "alice@example.com", Password: "wrong"})
	if err == nil || errors.Is(err, ErrAccountBanned) {
		t.Fatalf("wrong password: got %v, want invalid credentials (ban not told)", err)
	}
	if _, err := svc.FirebaseLogin(ctx, consent); !errors.Is(err, ErrAccountBanned) {
		t.Fatalf("google: got %v, want ErrAccountBanned", err)
	}
	// once linked, found by firebase_uid: still refused
	if _, err := svc.FirebaseLogin(ctx, consent); !errors.Is(err, ErrAccountBanned) {
		t.Fatalf("google again: got %v, want ErrAccountBanned", err)
	}
}

func TestBanBumpsEachCellOnce(t *testing.T) {
	zones := &countZones{}
	store := &fakeModStore{places: []repository.MessagePlace{
		{Latitude: 50.8501, Longitude: 4.3501, Visibility: "public"},
		{Latitude: 50.8502, Longitude: 4.3502, Visibility: "public"},  // same cell
		{Latitude: 51.2194, Longitude: 4.4025, Visibility: "public"},  // Antwerp
		{Latitude: 50.6326, Longitude: 5.5797, Visibility: "private"}, // never on a map
	}}
	svc := NewAdminModerationService(store, nil, zones)
	if err := svc.Moderate(context.Background(), "id1", model.ModerationBan); err != nil {
		t.Fatal(err)
	}
	if zones.bumps != 2 {
		t.Fatalf("bumps=%d, want 2", zones.bumps)
	}
	if len(store.actions) != 1 || store.actions[0] != "id1:ban" {
		t.Fatalf("actions=%v", store.actions)
	}
}

func TestBanErrors(t *testing.T) {
	for _, want := range []error{repository.ErrNotFound, repository.ErrOfficialAccount} {
		zones := &countZones{}
		store := &fakeModStore{err: want}
		err := NewAdminModerationService(store, nil, zones).Moderate(context.Background(), "x", model.ModerationBan)
		if !errors.Is(err, want) || zones.bumps != 0 {
			t.Fatalf("err=%v bumps=%d, want %v", err, zones.bumps, want)
		}
	}
}
