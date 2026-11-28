package service

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

func TestRegisterRequiresConsent(t *testing.T) {
	svc := NewAuthService(&fakeUserStore{hashes: map[string]string{}}, "secret", time.Hour)
	base := model.RegisterRequest{Username: "alice_test", Email: "a@example.test", Password: "password123"}

	for _, req := range []model.RegisterRequest{
		base,
		{Username: base.Username, Email: base.Email, Password: base.Password, AcceptTerms: true},
		{Username: base.Username, Email: base.Email, Password: base.Password, AgeConfirmed: true},
	} {
		if _, err := svc.Register(context.Background(), req); !errors.Is(err, ErrConsentRequired) {
			t.Fatalf("%+v: compte cree sans consentement complet (err=%v)", req, err)
		}
	}

	ok := base
	ok.AcceptTerms, ok.AgeConfirmed = true, true
	resp, err := svc.Register(context.Background(), ok)
	if err != nil || resp.Token == "" {
		t.Fatalf("inscription valide refusee: %v", err)
	}
}
