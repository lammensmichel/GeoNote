package model

import (
	"strings"
	"testing"
)

func TestWaitlistNormalize(t *testing.T) {
	r := WaitlistRequest{Email: "  Alice@Example.BE ", City: "  Louvain-la-\tNeuve ", Locale: " NL "}
	r.Normalize()
	if r.Email != "alice@example.be" || r.City != "Louvain-la- Neuve" || r.Locale != "nl" {
		t.Fatalf("normalise: %+v", r)
	}
	r = WaitlistRequest{}
	r.Normalize()
	if r.Locale != "fr" {
		t.Fatalf("langue par defaut %q, attendu fr", r.Locale)
	}
}

func TestWaitlistValidate(t *testing.T) {
	ok := WaitlistRequest{Email: "a@b.be", City: "Liège", Locale: "fr", AcceptPrivacy: true}
	if errs := ok.Validate(); len(errs) != 0 {
		t.Fatalf("valide refuse: %v", errs)
	}
	cases := []struct {
		name  string
		edit  func(*WaitlistRequest)
		field string
	}{
		{"email vide", func(r *WaitlistRequest) { r.Email = "" }, "email"},
		{"sans arobase", func(r *WaitlistRequest) { r.Email = "ab.be" }, "email"},
		{"sans point", func(r *WaitlistRequest) { r.Email = "a@localhost" }, "email"},
		{"nom affiche", func(r *WaitlistRequest) { r.Email = "Bob <a@b.be>" }, "email"},
		{"domaine en point", func(r *WaitlistRequest) { r.Email = "a@b.be." }, "email"},
		{"trop long", func(r *WaitlistRequest) { r.Email = strings.Repeat("a", 250) + "@b.be" }, "email"},
		{"ville vide", func(r *WaitlistRequest) { r.City = "" }, "city"},
		{"ville longue", func(r *WaitlistRequest) { r.City = strings.Repeat("é", 81) }, "city"},
		{"ville controle", func(r *WaitlistRequest) { r.City = "Gand\x00" }, "city"},
		{"langue", func(r *WaitlistRequest) { r.Locale = "de" }, "locale"},
		{"sans consentement", func(r *WaitlistRequest) { r.AcceptPrivacy = false }, "accept_privacy"},
	}
	for _, c := range cases {
		r := ok
		c.edit(&r)
		errs := r.Validate()
		if _, found := errs[c.field]; !found || len(errs) != 1 {
			t.Errorf("%s: erreurs %v, attendu seulement %q", c.name, errs, c.field)
		}
	}
	long := ok
	long.City = strings.Repeat("é", 80)
	if errs := long.Validate(); len(errs) != 0 {
		t.Fatalf("80 caracteres refuses: %v", errs)
	}
}
