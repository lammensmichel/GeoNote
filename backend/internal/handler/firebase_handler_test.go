package handler

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/firebaseauth"
	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/service"
)

type okVerifier struct{}

func (okVerifier) Verify(_ context.Context, tok string) (*firebaseauth.Identity, error) {
	if tok != "good" {
		return nil, firebaseauth.ErrInvalidToken
	}
	return &firebaseauth.Identity{UID: "g1", Email: "new@example.com", EmailVerified: true, Name: "New User", Provider: "google.com", AuthTime: time.Now()}, nil
}

// newAccountStore has no account: every sign-in creates one.
type newAccountStore struct{ created *model.User }

func (s *newAccountStore) GetByFirebaseUID(context.Context, string) (*model.User, error) {
	if s.created != nil {
		return s.created, nil
	}
	return nil, repository.ErrNotFound
}
func (s *newAccountStore) LinkFirebaseByEmail(context.Context, string, string, string) (*model.User, error) {
	return nil, repository.ErrNotFound
}
func (s *newAccountStore) GetFirebaseUID(_ context.Context, id string) (string, error) {
	if id == "u-google" {
		return "g1", nil
	}
	return "", nil
}
func (s *newAccountStore) CreateExternal(_ context.Context, u *model.User, _, _ string) error {
	if u.Username == "taken" {
		return repository.ErrUsernameTaken
	}
	u.ID, u.CreatedAt = "u-new", time.Now()
	s.created = u
	return nil
}

func TestFirebaseLoginHandler(t *testing.T) {
	tests := []struct {
		name       string
		enabled    bool
		body       string
		wantStatus int
		wantCode   string
	}{
		{"not configured", false, `{"id_token":"good"}`, http.StatusServiceUnavailable, "EXTERNAL_AUTH_DISABLED"},
		{"no body", true, ``, http.StatusBadRequest, "INVALID_JSON"},
		{"missing token", true, `{}`, http.StatusBadRequest, "VALIDATION_ERROR"},
		{"bad token", true, `{"id_token":"forged","accept_terms":true,"age_confirmed":true}`, http.StatusUnauthorized, "INVALID_TOKEN"},
		{"new account without consent", true, `{"id_token":"good"}`, http.StatusBadRequest, "CONSENT_REQUIRED"},
		{"new account without username", true, `{"id_token":"good","accept_terms":true,"age_confirmed":true}`, http.StatusBadRequest, "USERNAME_REQUIRED"},
		{"invalid username", true, `{"id_token":"good","accept_terms":true,"age_confirmed":true,"username":"New User"}`, http.StatusBadRequest, "VALIDATION_ERROR"},
		{"username taken", true, `{"id_token":"good","accept_terms":true,"age_confirmed":true,"username":"taken"}`, http.StatusConflict, "USERNAME_TAKEN"},
		{"new account", true, `{"id_token":"good","accept_terms":true,"age_confirmed":true,"username":"promeneur"}`, http.StatusOK, ""},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			svc := service.NewAuthService(&memUserStore{}, "secret", time.Hour)
			if tc.enabled {
				svc.EnableFirebase(okVerifier{}, &newAccountStore{})
			}
			rec := httptest.NewRecorder()
			NewAuthHandler(svc).FirebaseLogin(rec, httptest.NewRequest(http.MethodPost, "/api/v1/auth/firebase", strings.NewReader(tc.body)))

			if rec.Code != tc.wantStatus {
				t.Fatalf("status = %d, want %d (body %s)", rec.Code, tc.wantStatus, rec.Body.String())
			}
			var resp struct {
				Success bool                `json:"success"`
				Data    *model.AuthResponse `json:"data"`
				Error   *model.APIError     `json:"error"`
			}
			if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
				t.Fatalf("invalid JSON: %v", err)
			}
			if tc.wantCode != "" {
				if resp.Error == nil || resp.Error.Code != tc.wantCode {
					t.Fatalf("error = %+v, want %s", resp.Error, tc.wantCode)
				}
				return
			}
			// Same shape as POST /auth/login: {"token", "user"}.
			if resp.Data == nil || resp.Data.Token == "" || resp.Data.User.ID != "u-new" || resp.Data.User.Username != "promeneur" {
				t.Fatalf("unexpected response: %s", rec.Body.String())
			}
			if uid, err := svc.ValidateToken(resp.Data.Token); err != nil || uid != "u-new" {
				t.Fatalf("returned token is not a GeoNote session: %v %q", err, uid)
			}
		})
	}
}

func TestDeleteAccountWithTokenHandler(t *testing.T) {
	tests := []struct {
		name       string
		enabled    bool
		userID     string
		body       string
		wantStatus int
		wantCode   string
	}{
		{"not configured", false, "u-google", `{"id_token":"good"}`, http.StatusServiceUnavailable, "EXTERNAL_AUTH_DISABLED"},
		{"bad token", true, "u-google", `{"id_token":"forged"}`, http.StatusUnauthorized, "INVALID_TOKEN"},
		{"token of another account", true, "u-other", `{"id_token":"good"}`, http.StatusForbidden, "WRONG_ACCOUNT"},
		{"deleted", true, "u-google", `{"id_token":"good"}`, http.StatusOK, ""},
	}
	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			store := &memUserStore{hashes: map[string]string{"u-google": "", "u-other": ""}}
			svc := service.NewAuthService(store, "secret", time.Hour)
			if tc.enabled {
				svc.EnableFirebase(okVerifier{}, &newAccountStore{})
			}
			req := httptest.NewRequest(http.MethodDelete, "/api/v1/me", strings.NewReader(tc.body))
			req = req.WithContext(context.WithValue(req.Context(), middleware.UserIDKey, tc.userID))
			rec := httptest.NewRecorder()
			NewAuthHandler(svc).DeleteAccount(rec, req)

			if rec.Code != tc.wantStatus {
				t.Fatalf("status = %d, want %d (body %s)", rec.Code, tc.wantStatus, rec.Body.String())
			}
			var resp model.APIResponse
			if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
				t.Fatal(err)
			}
			if tc.wantCode != "" && (resp.Error == nil || resp.Error.Code != tc.wantCode) {
				t.Fatalf("error = %+v, want %s", resp.Error, tc.wantCode)
			}
			_, still := store.hashes[tc.userID]
			if still == (tc.wantStatus == http.StatusOK) {
				t.Fatalf("still present = %v after status %d", still, rec.Code)
			}
		})
	}
}
