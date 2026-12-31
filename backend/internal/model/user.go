package model

import (
	"regexp"
	"time"
)

// UsernamePattern : meme regle que la contrainte username_format de la table
// users (migration 001).
var UsernamePattern = regexp.MustCompile(`^[a-zA-Z0-9_]{3,30}$`)

type User struct {
	ID           string  `json:"id"`
	Username     string  `json:"username"`
	Email        string  `json:"email,omitempty"`
	PasswordHash string  `json:"-"`
	AvatarURL    *string `json:"avatar_url,omitempty"`
	IsAnonymous  bool    `json:"is_anonymous"`
	// AuthProvider : "email" (mot de passe) ou le fournisseur Firebase
	// ("google.com"...). Un compte non "email" n'a pas de mot de passe :
	// l'appli confirme alors la suppression par une reconnexion Google.
	AuthProvider string `json:"auth_provider"`
	// RulesAccepted : la personne a accepté la version en cours des « Règles
	// de GeoNote » (RulesVersion). Sinon l'appli les montre avant de publier.
	RulesAccepted bool      `json:"rules_accepted"`
	CreatedAt     time.Time `json:"created_at"`
	// Banned : compte banni dans l'outil de modération (#89, users.banned_at).
	// Jamais dans les réponses : la connexion est refusée (ACCOUNT_BANNED).
	Banned bool `json:"-"`
}

// TermsVersion identifie la version des conditions acceptees a l'inscription.
// A changer quand les CGU ou la politique de confidentialite changent.
const TermsVersion = "2026-12"

// RulesVersion identifie la version des « Règles de GeoNote » (ticket #88),
// dont le texte est dans l'appli (fichiers ARB, rulesItem*) : à changer en
// même temps que kRulesVersion (mobile/lib/widgets/rules_sheet.dart) quand
// les règles changent ; chacun doit alors les accepter à nouveau.
// Lettres, chiffres et tirets seulement (utilisé tel quel dans le SQL).
const RulesVersion = "2026-12"

// AcceptRulesRequest : POST /api/v1/me/rules. Version = celle que l'appli a
// montrée ; une autre que RulesVersion est refusée (409 RULES_OUTDATED).
type AcceptRulesRequest struct {
	Version string `json:"version"`
}

// MinimumAge : age minimum pour s'inscrire (RGPD en Belgique : 13 ans, mais
// GeoNote partage une position ; choix du ticket #4 : 16 ans).
const MinimumAge = 16

type RegisterRequest struct {
	Username string `json:"username"`
	Email    string `json:"email"`
	Password string `json:"password"`
	// AcceptTerms : case « J'accepte les conditions d'utilisation et la
	// politique de confidentialite ».
	AcceptTerms bool `json:"accept_terms"`
	// AgeConfirmed : case « J'ai 16 ans ou plus ».
	AgeConfirmed bool `json:"age_confirmed"`
}

func (r RegisterRequest) Validate() map[string]string {
	errs := make(map[string]string)
	if len(r.Username) < 3 || len(r.Username) > 30 {
		errs["username"] = "doit contenir entre 3 et 30 caracteres"
	}
	if r.Email == "" {
		errs["email"] = "requis"
	}
	if len(r.Password) < 8 {
		errs["password"] = "8 caracteres minimum"
	}
	if !r.AcceptTerms {
		errs["accept_terms"] = "acceptez les conditions d'utilisation et la politique de confidentialite"
	}
	if !r.AgeConfirmed {
		errs["age_confirmed"] = "GeoNote est reserve aux 16 ans et plus"
	}
	return errs
}

type LoginRequest struct {
	Email    string `json:"email"`
	Password string `json:"password"`
}

func (r LoginRequest) Validate() map[string]string {
	errs := make(map[string]string)
	if r.Email == "" {
		errs["email"] = "requis"
	}
	if r.Password == "" {
		errs["password"] = "requis"
	}
	return errs
}

type AuthResponse struct {
	Token string `json:"token"`
	User  User   `json:"user"`
}

// DeleteAccountRequest confirms an account deletion with the password or,
// for an account without password (Google...), with a Firebase ID token
// from a sign-in made less than 5 minutes ago.
type DeleteAccountRequest struct {
	Password string `json:"password"`
	IDToken  string `json:"id_token"`
}

func (r DeleteAccountRequest) Validate() map[string]string {
	errs := make(map[string]string)
	if r.Password == "" && r.IDToken == "" {
		errs["password"] = "requis (ou id_token)"
	}
	return errs
}

// FirebaseLoginRequest : POST /api/v1/auth/firebase. Le consentement et le
// pseudo ne sont exiges que si un compte doit etre cree (meme regle que
// RegisterRequest) : le pseudo est choisi par la personne, jamais fabrique
// a partir de son nom Google (promesse de la politique de confidentialite).
type FirebaseLoginRequest struct {
	IDToken      string `json:"id_token"`
	AcceptTerms  bool   `json:"accept_terms"`
	AgeConfirmed bool   `json:"age_confirmed"`
	Username     string `json:"username,omitempty"`
}

func (r FirebaseLoginRequest) Validate() map[string]string {
	errs := make(map[string]string)
	if r.IDToken == "" {
		errs["id_token"] = "requis"
	}
	if r.Username != "" && !UsernamePattern.MatchString(r.Username) {
		errs["username"] = "3 a 30 lettres, chiffres ou _"
	}
	return errs
}
