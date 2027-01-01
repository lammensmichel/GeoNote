package service

import (
	"context"
	"crypto/subtle"
	"errors"
	"fmt"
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
	// ErrUsernameRequired : creation d'un compte sans pseudo choisi.
	ErrUsernameRequired = errors.New("pseudo requis")
	// ErrUsernameTaken : le pseudo choisi est deja pris.
	ErrUsernameTaken = errors.New("pseudo deja utilise")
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

// FirebaseLogin signs in with a Firebase ID token and returns the same
// response as Login. The account is found by firebase_uid; else the
// existing account with the same email is linked, only if the provider
// verified that email; else an account is created (consent and a chosen
// username required, as for Register).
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
	if user.Banned {
		return nil, ErrAccountBanned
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
	// The person picks the username: deriving it from the Google name would
	// make a real name public.
	if req.Username == "" {
		return nil, ErrUsernameRequired
	}
	user := &model.User{Username: req.Username, Email: id.Email}
	err := s.firebase.store.CreateExternal(ctx, user, id.UID, providerName(id))
	switch {
	case err == nil:
		return user, nil
	case errors.Is(err, repository.ErrUsernameTaken):
		return nil, ErrUsernameTaken
	case errors.Is(err, repository.ErrFirebaseUIDTaken):
		// Two sign-ins at the same time: the other one created it.
		return s.firebase.store.GetByFirebaseUID(ctx, id.UID)
	case errors.Is(err, repository.ErrUserExists):
		return nil, ErrExternalEmailInUse
	default:
		return nil, err
	}
}
