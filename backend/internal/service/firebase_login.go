package service

import (
	"context"
	"crypto/rand"
	"crypto/subtle"
	"errors"
	"fmt"
	"math/big"
	"strings"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/firebaseauth"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// Errors returned by FirebaseLogin.
var (
	// ErrExternalAuthDisabled : FIREBASE_PROJECT_ID n'est pas configure.
	ErrExternalAuthDisabled = errors.New("connexion externe non configuree")
	// ErrInvalidExternalToken : jeton Firebase refuse (signature, aud, exp...).
	ErrInvalidExternalToken = errors.New("jeton de connexion invalide")
	// ErrExternalEmailMissing : le fournisseur n'a pas donne d'e-mail.
	ErrExternalEmailMissing = errors.New("e-mail manquant")
	// ErrExternalEmailInUse : un compte existe avec cet e-mail mais ne peut
	// pas etre lie (e-mail non verifie par le fournisseur, ou deja lie a un
	// autre compte Firebase).
	ErrExternalEmailInUse = errors.New("e-mail deja utilise")
	// ErrReauthRequired : suppression avec un jeton dont la connexion date
	// de plus de reauthMaxAge.
	ErrReauthRequired = errors.New("reconnexion recente requise")
	// ErrWrongExternalAccount : le jeton est celui d'un autre utilisateur
	// (ou le compte n'est lie a aucun compte Firebase).
	ErrWrongExternalAccount = errors.New("jeton d'un autre compte")
)

// reauthMaxAge : age maximal de la connexion Google pour supprimer un compte.
const reauthMaxAge = 5 * time.Minute

// TokenVerifier checks a Firebase ID token. *firebaseauth.Verifier
// implements it; tests use a fake.
type TokenVerifier interface {
	Verify(ctx context.Context, idToken string) (*firebaseauth.Identity, error)
}

// FirebaseUserStore is the part of the user repository used by
// FirebaseLogin. *repository.UserRepo implements it.
type FirebaseUserStore interface {
	GetByFirebaseUID(ctx context.Context, uid string) (*model.User, error)
	LinkFirebaseByEmail(ctx context.Context, email, uid, provider string) (*model.User, error)
	CreateExternal(ctx context.Context, user *model.User, uid, provider string) error
	GetFirebaseUID(ctx context.Context, id string) (string, error)
}

type firebaseLogin struct {
	verifier TokenVerifier
	store    FirebaseUserStore
}

// EnableFirebase turns on POST /auth/firebase. Without it, FirebaseLogin
// returns ErrExternalAuthDisabled.
func (s *AuthService) EnableFirebase(v TokenVerifier, store FirebaseUserStore) {
	s.firebase = &firebaseLogin{verifier: v, store: store}
}

// FirebaseEnabled reports whether EnableFirebase was called.
func (s *AuthService) FirebaseEnabled() bool { return s.firebase != nil }

// maxUsernameAttempts bounds the retries when the derived username is taken.
const maxUsernameAttempts = 8

// FirebaseLogin signs in with a Firebase ID token and returns the same
// response as Login. The account is found by firebase_uid; else the
// existing account with the same email is linked, only if the provider
// verified that email; else an account is created (consent required, as
// for Register).
func (s *AuthService) FirebaseLogin(ctx context.Context, req model.FirebaseLoginRequest) (*model.AuthResponse, error) {
	if s.firebase == nil {
		return nil, ErrExternalAuthDisabled
	}
	id, err := s.firebase.verifier.Verify(ctx, req.IDToken)
	if err != nil {
		if errors.Is(err, firebaseauth.ErrInvalidToken) {
			return nil, fmt.Errorf("%w: %v", ErrInvalidExternalToken, err)
		}
		return nil, err // Google keys unreachable: server-side problem
	}

	user, err := s.findOrLink(ctx, id)
	if errors.Is(err, repository.ErrNotFound) {
		user, err = s.createExternal(ctx, id, req)
	}
	if err != nil {
		return nil, err
	}

	token, err := s.generateToken(user.ID)
	if err != nil {
		return nil, err
	}
	return &model.AuthResponse{Token: token, User: *user}, nil
}

// findOrLink returns the account for this identity, or ErrNotFound.
func (s *AuthService) findOrLink(ctx context.Context, id *firebaseauth.Identity) (*model.User, error) {
	user, err := s.firebase.store.GetByFirebaseUID(ctx, id.UID)
	if !errors.Is(err, repository.ErrNotFound) {
		return user, err
	}
	// Linking by email only with an address the provider has verified:
	// otherwise anyone could take over an account by creating a provider
	// account with someone else's email.
	if !id.EmailVerified || id.Email == "" {
		return nil, repository.ErrNotFound
	}
	return s.firebase.store.LinkFirebaseByEmail(ctx, id.Email, id.UID, providerName(id))
}

func providerName(id *firebaseauth.Identity) string {
	if id.Provider == "" {
		return "firebase"
	}
	return id.Provider
}

// DeleteAccountWithToken deletes an account (like DeleteAccount) after
// checking a Firebase ID token instead of the password: the token must
// belong to the account's linked Firebase user and come from a sign-in
// made less than 5 minutes ago, so an old session cannot erase the account.
func (s *AuthService) DeleteAccountWithToken(ctx context.Context, userID, idToken string) error {
	if s.firebase == nil {
		return ErrExternalAuthDisabled
	}
	id, err := s.firebase.verifier.Verify(ctx, idToken)
	if err != nil {
		if errors.Is(err, firebaseauth.ErrInvalidToken) {
			return fmt.Errorf("%w: %v", ErrInvalidExternalToken, err)
		}
		return err
	}
	uid, err := s.firebase.store.GetFirebaseUID(ctx, userID)
	if errors.Is(err, repository.ErrNotFound) {
		return ErrUserNotFound
	}
	if err != nil {
		return err
	}
	if uid == "" || subtle.ConstantTimeCompare([]byte(uid), []byte(id.UID)) != 1 {
		return ErrWrongExternalAccount
	}
	if s.now().Sub(id.AuthTime) > reauthMaxAge {
		return ErrReauthRequired
	}
	return s.deleteUser(ctx, userID)
}

func (s *AuthService) createExternal(ctx context.Context, id *firebaseauth.Identity, req model.FirebaseLoginRequest) (*model.User, error) {
	if !req.AcceptTerms || !req.AgeConfirmed {
		return nil, ErrConsentRequired
	}
	if id.Email == "" {
		return nil, ErrExternalEmailMissing
	}
	provider := providerName(id)

	base := DeriveUsername(id.Name, id.Email)
	for attempt := 0; attempt < maxUsernameAttempts; attempt++ {
		user := &model.User{Username: usernameCandidate(base, attempt), Email: id.Email}
		err := s.firebase.store.CreateExternal(ctx, user, id.UID, provider)
		switch {
		case err == nil:
			return user, nil
		case errors.Is(err, repository.ErrUsernameTaken):
			continue
		case errors.Is(err, repository.ErrFirebaseUIDTaken):
			// Two sign-ins at the same time: the other one created it.
			return s.firebase.store.GetByFirebaseUID(ctx, id.UID)
		case errors.Is(err, repository.ErrUserExists):
			return nil, ErrExternalEmailInUse
		default:
			return nil, err
		}
	}
	return nil, fmt.Errorf("aucun pseudo libre pour %q", base)
}

const (
	usernameMin = 3
	usernameMax = 30
	// Room left for "_1234" when the name is taken.
	usernameBaseMax = usernameMax - 5
)

var accents = strings.NewReplacer(
	"à", "a", "á", "a", "â", "a", "ã", "a", "ä", "a", "å", "a", "æ", "ae",
	"ç", "c", "è", "e", "é", "e", "ê", "e", "ë", "e",
	"ì", "i", "í", "i", "î", "i", "ï", "i", "ñ", "n",
	"ò", "o", "ó", "o", "ô", "o", "õ", "o", "ö", "o", "ø", "o", "œ", "oe",
	"ù", "u", "ú", "u", "û", "u", "ü", "u", "ý", "y", "ÿ", "y", "ß", "ss",
)

// DeriveUsername builds a username matching ^[a-zA-Z0-9_]{3,30}$ from the
// display name, or else the email's local part. Never empty.
func DeriveUsername(name, email string) string {
	src := name
	if cleanUsername(src) == "" {
		src, _, _ = strings.Cut(email, "@")
	}
	u := cleanUsername(src)
	if u == "" {
		u = "user"
	}
	for len(u) < usernameMin {
		u += "_"
	}
	if len(u) > usernameBaseMax {
		u = strings.TrimRight(u[:usernameBaseMax], "_")
	}
	return u
}

// cleanUsername lowercases, drops accents, turns separators into "_" and
// removes every other character.
func cleanUsername(s string) string {
	s = accents.Replace(strings.ToLower(s))
	var b strings.Builder
	lastUnderscore := true // no leading "_"
	for _, r := range s {
		switch {
		case r >= 'a' && r <= 'z', r >= '0' && r <= '9':
			b.WriteRune(r)
			lastUnderscore = false
		case r == '_' || r == ' ' || r == '.' || r == '-' || r == '+':
			if !lastUnderscore {
				b.WriteByte('_')
				lastUnderscore = true
			}
		}
	}
	return strings.TrimRight(b.String(), "_")
}

// usernameCandidate returns base for the first attempt, then base plus a
// random 4-digit suffix.
func usernameCandidate(base string, attempt int) string {
	if attempt == 0 {
		return base
	}
	n, err := rand.Int(rand.Reader, big.NewInt(10000))
	if err != nil {
		return fmt.Sprintf("%s_%d", base, attempt)
	}
	return fmt.Sprintf("%s_%04d", base, n.Int64())
}
