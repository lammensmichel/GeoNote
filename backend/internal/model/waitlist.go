package model

import (
	"net/mail"
	"strings"
	"unicode"
	"unicode/utf8"
)

// WaitlistPrivacyVersion : version de la politique de confidentialite
// acceptee avec la case du formulaire (independante des CGU de l'appli) :
// texte de /{lang}/confidentialite, partie « Liste d'attente » comprise.
const WaitlistPrivacyVersion = "2026-12"

// WaitlistLocales : langues du site public.
var WaitlistLocales = map[string]bool{"fr": true, "nl": true, "en": true}

const (
	maxWaitlistEmail = 254
	maxWaitlistCity  = 80
)

// WaitlistRequest : corps de POST /api/v1/waitlist (site public).
// Website est un champ piege cache dans le formulaire : un humain le laisse
// vide, un robot le remplit souvent.
type WaitlistRequest struct {
	Email         string `json:"email"`
	City          string `json:"city"`
	Locale        string `json:"locale"`
	AcceptPrivacy bool   `json:"accept_privacy"`
	Website       string `json:"website"`
}

// Normalize enleve les espaces, met l'e-mail en minuscules et choisit le
// francais si la langue est absente.
func (r *WaitlistRequest) Normalize() {
	r.Email = strings.ToLower(strings.TrimSpace(r.Email))
	r.City = strings.Join(strings.Fields(r.City), " ")
	r.Locale = strings.ToLower(strings.TrimSpace(r.Locale))
	if r.Locale == "" {
		r.Locale = "fr"
	}
}

// IsBot : le champ piege est rempli.
func (r *WaitlistRequest) IsBot() bool {
	return strings.TrimSpace(r.Website) != ""
}

// Validate suppose Normalize deja appele.
func (r *WaitlistRequest) Validate() map[string]string {
	errs := map[string]string{}
	switch {
	case r.Email == "":
		errs["email"] = "requis"
	case len(r.Email) > maxWaitlistEmail || !validEmail(r.Email):
		errs["email"] = "adresse invalide"
	}
	n := utf8.RuneCountInString(r.City)
	switch {
	case n == 0:
		errs["city"] = "requis"
	case n > maxWaitlistCity || !utf8.ValidString(r.City) || strings.IndexFunc(r.City, unicode.IsControl) >= 0:
		errs["city"] = "ville invalide"
	}
	if !WaitlistLocales[r.Locale] {
		errs["locale"] = "fr, nl ou en"
	}
	if !r.AcceptPrivacy {
		errs["accept_privacy"] = "consentement requis"
	}
	return errs
}

// validEmail accepte une adresse simple « nom@domaine.tld » (pas de nom
// affiche, pas de chevrons) avec un point dans le domaine.
func validEmail(s string) bool {
	addr, err := mail.ParseAddress(s)
	if err != nil || addr.Address != s || addr.Name != "" {
		return false
	}
	at := strings.LastIndexByte(s, '@')
	domain := s[at+1:]
	return at > 0 && strings.Contains(domain, ".") &&
		!strings.HasPrefix(domain, ".") && !strings.HasSuffix(domain, ".")
}
