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
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/service"
)

type okVerifier struct{}

func (okVerifier) Verify(_ context.Context, tok string) (*firebaseauth.Identity, error) {
	if tok != "good" {
		return nil, firebaseauth.ErrInvalidToken
	}
	return &firebaseauth.Identity{UID: "g1", Email: "new@example.com", EmailVerified: true, Name: "New User", Provider: "google.com"}, nil
}

// newAccountStore has no account: every sign-in creates one.
type newAccountStore struct{ created *model.User }

func (s *newAccountStore) GetByFirebaseUID(context.Context, string) (*model.User, error) {
	if s.created != nil {
		return s.created, nil
	}
	return nil, repository.ErrNotFound
}
func (s *newAccountStore) LinkFirebaseByEmail(context.Context, string, string) (*model.User, error) {
	return nil, repository.ErrNotFound
}
func (s *newAccountStore) CreateExternal(_ context.Context, u *model.User, _, _ string) error {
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
		{"new account", true, `{"id_token":"good","accept_terms":true,"age_confirmed":true}`, http.StatusOK, ""},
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
			if resp.Data == nil || resp.Data.Token == "" || resp.Data.User.ID != "u-new" || resp.Data.User.Username != "new_user" {
				t.Fatalf("unexpected response: %s", rec.Body.String())
			}
			if uid, err := svc.ValidateToken(resp.Data.Token); err != nil || uid != "u-new" {
				t.Fatalf("returned token is not a GeoNote session: %v %q", err, uid)
			}
		})
	}
}
