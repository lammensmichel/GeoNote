package service

import (
	"context"
	"errors"
	"strings"
	"testing"
	"time"

	"golang.org/x/crypto/bcrypt"

	"github.com/mimi6060/GeoNote/backend/internal/firebaseauth"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// memAccount is one row of the fake users table.
type memAccount struct {
	user        model.User
	hash        string
	firebaseUID string
	provider    string
}

// memAccounts is an in-memory users table implementing UserStore and
// FirebaseUserStore with the same unique rules as PostgreSQL.
type memAccounts struct {
	rows   []*memAccount
	nextID int
}

func (m *memAccounts) find(pred func(*memAccount) bool) *memAccount {
	for _, a := range m.rows {
		if pred(a) {
			return a
		}
	}
	return nil
}

func (m *memAccounts) Create(_ context.Context, u *model.User) error {
	return m.insert(u, u.PasswordHash, "", "email")
}
func (m *memAccounts) insert(u *model.User, hash, uid, provider string) error {
	if m.find(func(a *memAccount) bool { return a.user.Username == u.Username }) != nil {
		return repository.ErrUsernameTaken
	}
	if m.find(func(a *memAccount) bool { return strings.EqualFold(a.user.Email, u.Email) }) != nil {
		return repository.ErrUserExists
	}
	if uid != "" && m.find(func(a *memAccount) bool { return a.firebaseUID == uid }) != nil {
		return repository.ErrFirebaseUIDTaken
	}
	m.nextID++
	u.ID = "id" + string(rune('0'+m.nextID))
	u.CreatedAt = time.Now()
	m.rows = append(m.rows, &memAccount{user: *u, hash: hash, firebaseUID: uid, provider: provider})
	return nil
}
func (m *memAccounts) GetByEmail(_ context.Context, email string) (*model.User, error) {
	a := m.find(func(a *memAccount) bool { return a.user.Email == email })
	if a == nil {
		return nil, repository.ErrNotFound
	}
	u := a.user
	u.PasswordHash = a.hash
	return &u, nil
}
func (m *memAccounts) GetByID(_ context.Context, id string) (*model.User, error) {
	a := m.find(func(a *memAccount) bool { return a.user.ID == id })
	if a == nil {
		return nil, repository.ErrNotFound
	}
	u := a.user
	return &u, nil
}
func (m *memAccounts) GetPasswordHash(_ context.Context, id string) (string, error) {
	a := m.find(func(a *memAccount) bool { return a.user.ID == id })
	if a == nil {
		return "", repository.ErrNotFound
	}
	return a.hash, nil
}
func (m *memAccounts) Delete(_ context.Context, id string) error {
	for i, a := range m.rows {
		if a.user.ID == id {
			m.rows = append(m.rows[:i], m.rows[i+1:]...)
			return nil
		}
	}
	return repository.ErrNotFound
}

func (m *memAccounts) GetByFirebaseUID(_ context.Context, uid string) (*model.User, error) {
	a := m.find(func(a *memAccount) bool { return a.firebaseUID == uid })
	if a == nil {
		return nil, repository.ErrNotFound
	}
	u := a.user
	return &u, nil
}
func (m *memAccounts) LinkFirebaseByEmail(_ context.Context, email, uid, provider string) (*model.User, error) {
	a := m.find(func(a *memAccount) bool { return strings.EqualFold(a.user.Email, email) && a.firebaseUID == "" })
	if a == nil {
		return nil, repository.ErrNotFound
	}
	a.firebaseUID, a.hash, a.provider = uid, "", provider
	a.user.AuthProvider = provider
	u := a.user
	return &u, nil
}
func (m *memAccounts) GetFirebaseUID(_ context.Context, id string) (string, error) {
	a := m.find(func(a *memAccount) bool { return a.user.ID == id })
	if a == nil {
		return "", repository.ErrNotFound
	}
	return a.firebaseUID, nil
}
func (m *memAccounts) CreateExternal(_ context.Context, u *model.User, uid, provider string) error {
	return m.insert(u, "", uid, provider)
}

// fakeVerifier accepts "ok" and returns its identity.
type fakeVerifier struct{ id firebaseauth.Identity }

func (f fakeVerifier) Verify(_ context.Context, tok string) (*firebaseauth.Identity, error) {
	if tok != "ok" {
		return nil, firebaseauth.ErrInvalidToken
	}
	id := f.id
	return &id, nil
}

func newFirebaseService(t *testing.T, id firebaseauth.Identity) (*AuthService, *memAccounts) {
	t.Helper()
	store := &memAccounts{}
	hash, err := bcrypt.GenerateFromPassword([]byte("password123"), bcrypt.MinCost)
	if err != nil {
		t.Fatal(err)
	}
	if err := store.Create(context.Background(), &model.User{Username: "alice", Email: "alice@example.com", PasswordHash: string(hash)}); err != nil {
		t.Fatal(err)
	}
	svc := NewAuthService(store, "secret", time.Hour)
	svc.EnableFirebase(fakeVerifier{id: id}, store)
	return svc, store
}

var consent = model.FirebaseLoginRequest{IDToken: "ok", AcceptTerms: true, AgeConfirmed: true, Username: "bob"}

func TestFirebaseLoginDisabled(t *testing.T) {
	svc := NewAuthService(&memAccounts{}, "secret", time.Hour)
	if svc.FirebaseEnabled() {
		t.Fatal("enabled without EnableFirebase")
	}
	if _, err := svc.FirebaseLogin(context.Background(), consent); !errors.Is(err, ErrExternalAuthDisabled) {
		t.Fatalf("got %v, want ErrExternalAuthDisabled", err)
	}
}

func TestFirebaseLoginInvalidToken(t *testing.T) {
	svc, _ := newFirebaseService(t, firebaseauth.Identity{UID: "g1", Email: "new@example.com", EmailVerified: true})
	req := consent
	req.IDToken = "forged"
	if _, err := svc.FirebaseLogin(context.Background(), req); !errors.Is(err, ErrInvalidExternalToken) {
		t.Fatalf("got %v, want ErrInvalidExternalToken", err)
	}
}

func TestFirebaseLoginLinksVerifiedEmail(t *testing.T) {
	svc, store := newFirebaseService(t, firebaseauth.Identity{
		UID: "g1", Email: "Alice@Example.com", EmailVerified: true, Name: "Alice M", Provider: "google.com",
	})
	// No consent needed: the account already exists.
	resp, err := svc.FirebaseLogin(context.Background(), model.FirebaseLoginRequest{IDToken: "ok"})
	if err != nil {
		t.Fatal(err)
	}
	if resp.Token == "" || resp.User.Username != "alice" {
		t.Fatalf("not logged into the existing account: %+v", resp.User)
	}
	if len(store.rows) != 1 || store.rows[0].firebaseUID != "g1" {
		t.Fatal("existing account must be linked, not duplicated")
	}
	if resp.User.AuthProvider != "google.com" {
		t.Fatalf("auth_provider = %q, want google.com", resp.User.AuthProvider)
	}
	// Linking erases the password: whoever created the account with this
	// email (maybe not its owner) loses access.
	if _, err := svc.Login(context.Background(), model.LoginRequest{Email: "alice@example.com", Password: "password123"}); err == nil {
		t.Fatal("old password still accepted after linking")
	}

	// Next time, found by firebase_uid.
	if resp2, err := svc.FirebaseLogin(context.Background(), model.FirebaseLoginRequest{IDToken: "ok"}); err != nil || resp2.User.ID != resp.User.ID {
		t.Fatalf("second login: %v %+v", err, resp2)
	}
}

func TestFirebaseLoginNeverLinksUnverifiedEmail(t *testing.T) {
	svc, store := newFirebaseService(t, firebaseauth.Identity{UID: "g1", Email: "alice@example.com", EmailVerified: false})

	_, err := svc.FirebaseLogin(context.Background(), consent)
	if !errors.Is(err, ErrExternalEmailInUse) {
		t.Fatalf("got %v, want ErrExternalEmailInUse", err)
	}
	if store.rows[0].firebaseUID != "" || len(store.rows) != 1 {
		t.Fatal("an unverified email must never be linked to an existing account")
	}
}

func TestFirebaseLoginCreatesAccount(t *testing.T) {
	svc, store := newFirebaseService(t, firebaseauth.Identity{
		UID: "g2", Email: "bob@example.com", EmailVerified: true, Name: "Bob", Provider: "google.com",
	})

	// New account without consent: refused, nothing created.
	for _, req := range []model.FirebaseLoginRequest{
		{IDToken: "ok"},
		{IDToken: "ok", AcceptTerms: true},
		{IDToken: "ok", AgeConfirmed: true},
	} {
		if _, err := svc.FirebaseLogin(context.Background(), req); !errors.Is(err, ErrConsentRequired) {
			t.Fatalf("%+v: got %v, want ErrConsentRequired", req, err)
		}
	}
	if len(store.rows) != 1 {
		t.Fatal("account created without consent")
	}

	resp, err := svc.FirebaseLogin(context.Background(), consent)
	if err != nil {
		t.Fatal(err)
	}
	if resp.User.Username != "bob" || resp.User.Email != "bob@example.com" || resp.Token == "" {
		t.Fatalf("unexpected account: %+v", resp)
	}
	created := store.rows[1]
	if created.hash != "" || created.firebaseUID != "g2" || created.provider != "google.com" {
		t.Fatalf("unexpected row: %+v", created)
	}

	// Empty password: password login must be refused, whatever is typed.
	for _, pw := range []string{"", "x", "password123"} {
		if _, err := svc.Login(context.Background(), model.LoginRequest{Email: "bob@example.com", Password: pw}); err == nil {
			t.Fatalf("password login accepted for a Google account (password %q)", pw)
		}
	}
}

func TestFirebaseLoginUsernameTaken(t *testing.T) {
	// "alice" is taken by the password account: refused, nothing created,
	// never a silent suffix.
	svc, store := newFirebaseService(t, firebaseauth.Identity{UID: "g3", Email: "other@example.com", EmailVerified: true, Name: "Alice"})
	req := consent
	req.Username = "alice"
	if _, err := svc.FirebaseLogin(context.Background(), req); !errors.Is(err, ErrUsernameTaken) {
		t.Fatalf("got %v, want ErrUsernameTaken", err)
	}
	if len(store.rows) != 1 {
		t.Fatal("account created with a taken username")
	}
}

func TestFirebaseLoginUsernameRequired(t *testing.T) {
	// The Google name must never become the username.
	svc, store := newFirebaseService(t, firebaseauth.Identity{UID: "g4", Email: "jean@example.com", EmailVerified: true, Name: "Jean Dupont"})
	req := consent
	req.Username = ""
	if _, err := svc.FirebaseLogin(context.Background(), req); !errors.Is(err, ErrUsernameRequired) {
		t.Fatalf("got %v, want ErrUsernameRequired", err)
	}
	if len(store.rows) != 1 {
		t.Fatal("account created without a chosen username")
	}
	req.Username = "promeneur_42"
	resp, err := svc.FirebaseLogin(context.Background(), req)
	if err != nil {
		t.Fatal(err)
	}
	if resp.User.Username != "promeneur_42" {
		t.Fatalf("username %q, want the chosen one", resp.User.Username)
	}
}

func TestFirebaseLoginRequestValidate(t *testing.T) {
	for _, u := range []string{"", "bob", "Bob_42", strings.Repeat("a", 30)} {
		if errs := (model.FirebaseLoginRequest{IDToken: "x", Username: u}).Validate(); len(errs) != 0 {
			t.Errorf("username %q refused: %v", u, errs)
		}
	}
	for _, u := range []string{"ab", "jean dupont", "élise", "a-b-c", strings.Repeat("a", 31)} {
		if errs := (model.FirebaseLoginRequest{IDToken: "x", Username: u}).Validate(); errs["username"] == "" {
			t.Errorf("username %q accepted", u)
		}
	}
}

func TestLoginRefusesEmptyPasswordHash(t *testing.T) {
	store := &memAccounts{}
	if err := store.Create(context.Background(), &model.User{Username: "nopw", Email: "nopw@example.com"}); err != nil {
		t.Fatal(err)
	}
	svc := NewAuthService(store, "secret", time.Hour)
	for _, pw := range []string{"", " ", "anything"} {
		if _, err := svc.Login(context.Background(), model.LoginRequest{Email: "nopw@example.com", Password: pw}); err == nil {
			t.Fatalf("login accepted with empty hash and password %q", pw)
		}
	}
	if err := svc.DeleteAccount(context.Background(), "id1", ""); !errors.Is(err, ErrWrongPassword) {
		t.Fatalf("delete with empty hash: got %v, want ErrWrongPassword", err)
	}
}

// tokenVerifier maps tokens to identities.
type tokenVerifier map[string]firebaseauth.Identity

func (v tokenVerifier) Verify(_ context.Context, tok string) (*firebaseauth.Identity, error) {
	id, ok := v[tok]
	if !ok {
		return nil, firebaseauth.ErrInvalidToken
	}
	return &id, nil
}

func TestDeleteAccountWithToken(t *testing.T) {
	ctx := context.Background()
	now := time.Now()
	setup := func(t *testing.T) (*AuthService, *memAccounts, string) {
		t.Helper()
		store := &memAccounts{}
		g := &model.User{Username: "gina", Email: "gina@example.com"}
		if err := store.CreateExternal(ctx, g, "uid-gina", "google.com"); err != nil {
			t.Fatal(err)
		}
		if err := store.CreateExternal(ctx, &model.User{Username: "mallory", Email: "m@example.com"}, "uid-mallory", "google.com"); err != nil {
			t.Fatal(err)
		}
		pw := &model.User{Username: "paul", Email: "paul@example.com", PasswordHash: "x"}
		if err := store.Create(ctx, pw); err != nil {
			t.Fatal(err)
		}
		svc := NewAuthService(store, "secret", time.Hour)
		svc.now = func() time.Time { return now }
		svc.EnableFirebase(tokenVerifier{
			"fresh":       {UID: "uid-gina", AuthTime: now.Add(-time.Minute)},
			"old":         {UID: "uid-gina", AuthTime: now.Add(-6 * time.Minute)},
			"other-user":  {UID: "uid-mallory", AuthTime: now.Add(-time.Minute)},
			"no-firebase": {UID: "uid-nobody", AuthTime: now.Add(-time.Minute)},
		}, store)
		return svc, store, g.ID
	}
	gone := func(store *memAccounts, id string) bool {
		_, err := store.GetByID(ctx, id)
		return errors.Is(err, repository.ErrNotFound)
	}

	t.Run("recent sign-in of the same user deletes", func(t *testing.T) {
		svc, store, gina := setup(t)
		hook := 0
		svc.OnAccountDeleted(func(context.Context) { hook++ })
		if err := svc.DeleteAccountWithToken(ctx, gina, "fresh"); err != nil {
			t.Fatal(err)
		}
		if !gone(store, gina) || hook != 1 {
			t.Fatal("account not deleted or hook not run")
		}
	})
	t.Run("token of another user is refused", func(t *testing.T) {
		svc, store, gina := setup(t)
		if err := svc.DeleteAccountWithToken(ctx, gina, "other-user"); !errors.Is(err, ErrWrongExternalAccount) {
			t.Fatalf("got %v, want ErrWrongExternalAccount", err)
		}
		if gone(store, gina) {
			t.Fatal("deleted with another user's token")
		}
	})
	t.Run("sign-in older than 5 minutes is refused", func(t *testing.T) {
		svc, store, gina := setup(t)
		if err := svc.DeleteAccountWithToken(ctx, gina, "old"); !errors.Is(err, ErrReauthRequired) {
			t.Fatalf("got %v, want ErrReauthRequired", err)
		}
		if gone(store, gina) {
			t.Fatal("deleted with an old sign-in")
		}
	})
	t.Run("password account cannot be deleted with a token", func(t *testing.T) {
		svc, store, _ := setup(t)
		paul := store.rows[2].user.ID
		if err := svc.DeleteAccountWithToken(ctx, paul, "no-firebase"); !errors.Is(err, ErrWrongExternalAccount) {
			t.Fatalf("got %v, want ErrWrongExternalAccount", err)
		}
	})
	t.Run("invalid token", func(t *testing.T) {
		svc, _, gina := setup(t)
		if err := svc.DeleteAccountWithToken(ctx, gina, "forged"); !errors.Is(err, ErrInvalidExternalToken) {
			t.Fatalf("got %v, want ErrInvalidExternalToken", err)
		}
	})
	t.Run("unknown user", func(t *testing.T) {
		svc, _, _ := setup(t)
		if err := svc.DeleteAccountWithToken(ctx, "ghost", "fresh"); !errors.Is(err, ErrUserNotFound) {
			t.Fatalf("got %v, want ErrUserNotFound", err)
		}
	})
	t.Run("firebase not configured", func(t *testing.T) {
		svc := NewAuthService(&memAccounts{}, "secret", time.Hour)
		if err := svc.DeleteAccountWithToken(ctx, "x", "fresh"); !errors.Is(err, ErrExternalAuthDisabled) {
			t.Fatalf("got %v, want ErrExternalAuthDisabled", err)
		}
	})
}
