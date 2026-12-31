package handler

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"regexp"
	"strings"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

type fakeRules struct {
	accepted  map[string]bool
	banned    map[string]bool
	acceptErr error
	checkErr  error
	checks    int
}

func (f *fakeRules) AcceptRules(_ context.Context, id string) error {
	if f.acceptErr != nil {
		return f.acceptErr
	}
	f.accepted[id] = true
	return nil
}

func (f *fakeRules) PublishState(_ context.Context, id string) (bool, bool, error) {
	f.checks++
	return f.accepted[id], f.banned[id], f.checkErr
}

const rulesUser = "22222222-2222-2222-2222-222222222222"

func rulesRequest(method, body string) *http.Request {
	ctx := context.WithValue(context.Background(), middleware.UserIDKey, rulesUser)
	return httptest.NewRequest(method, "/api/v1/me/rules", strings.NewReader(body)).WithContext(ctx)
}

func errorCode(t *testing.T, rec *httptest.ResponseRecorder) string {
	t.Helper()
	var resp model.APIResponse
	if err := json.Unmarshal(rec.Body.Bytes(), &resp); err != nil {
		t.Fatalf("reponse illisible: %v", err)
	}
	if resp.Error == nil {
		return ""
	}
	return resp.Error.Code
}

// The version is written as is in SQL (repository.rulesAcceptedSQL).
func TestRulesVersionIsSQLSafe(t *testing.T) {
	if !regexp.MustCompile(`^[A-Za-z0-9-]+$`).MatchString(model.RulesVersion) {
		t.Fatalf("RulesVersion %q : lettres, chiffres et tirets seulement", model.RulesVersion)
	}
}

func TestAcceptRules(t *testing.T) {
	cases := []struct {
		name     string
		body     string
		err      error
		wantCode int
		wantErr  string
		accepted bool
	}{
		{"version en cours", `{"version":"` + model.RulesVersion + `"}`, nil, http.StatusOK, "", true},
		{"ancienne version", `{"version":"2020-01"}`, nil, http.StatusConflict, "RULES_OUTDATED", false},
		{"sans version", `{}`, nil, http.StatusBadRequest, "VALIDATION_ERROR", false},
		{"JSON invalide", `{`, nil, http.StatusBadRequest, "INVALID_JSON", false},
		{"compte disparu", `{"version":"` + model.RulesVersion + `"}`, repository.ErrNotFound, http.StatusNotFound, "USER_NOT_FOUND", false},
		{"panne", `{"version":"` + model.RulesVersion + `"}`, errors.New("db down"), http.StatusInternalServerError, "RULES_ERROR", false},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			store := &fakeRules{accepted: map[string]bool{}, acceptErr: c.err}
			rec := httptest.NewRecorder()
			NewRulesHandler(store).Accept(rec, rulesRequest(http.MethodPost, c.body))
			if rec.Code != c.wantCode {
				t.Fatalf("code %d, attendu %d (%s)", rec.Code, c.wantCode, rec.Body.String())
			}
			if got := errorCode(t, rec); got != c.wantErr {
				t.Fatalf("erreur %q, attendue %q", got, c.wantErr)
			}
			if store.accepted[rulesUser] != c.accepted {
				t.Fatalf("accepte = %v, attendu %v", store.accepted[rulesUser], c.accepted)
			}
			if strings.Contains(rec.Body.String(), "db down") {
				t.Fatal("l'erreur interne ne doit pas etre renvoyee")
			}
		})
	}
}

func TestRequireRules(t *testing.T) {
	cases := []struct {
		name     string
		accepted bool
		banned   bool
		err      error
		wantCode int
		wantErr  string
		reached  bool
	}{
		{"regles acceptees", true, false, nil, http.StatusCreated, "", true},
		{"regles pas acceptees", false, false, nil, http.StatusForbidden, "RULES_NOT_ACCEPTED", false},
		{"compte banni", true, true, nil, http.StatusForbidden, "ACCOUNT_BANNED", false},
		{"banni sans regles", false, true, nil, http.StatusForbidden, "ACCOUNT_BANNED", false},
		{"panne", false, false, errors.New("db down"), http.StatusInternalServerError, "RULES_ERROR", false},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			store := &fakeRules{accepted: map[string]bool{rulesUser: c.accepted}, banned: map[string]bool{rulesUser: c.banned}, checkErr: c.err}
			reached := false
			next := http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
				reached = true
				w.WriteHeader(http.StatusCreated)
			})
			rec := httptest.NewRecorder()
			RequireRules(store)(next).ServeHTTP(rec, rulesRequest(http.MethodPost, `{}`))
			if rec.Code != c.wantCode {
				t.Fatalf("code %d, attendu %d", rec.Code, c.wantCode)
			}
			if reached != c.reached {
				t.Fatalf("handler atteint = %v, attendu %v", reached, c.reached)
			}
			if c.wantErr != "" {
				if got := errorCode(t, rec); got != c.wantErr {
					t.Fatalf("erreur %q, attendue %q", got, c.wantErr)
				}
			}
			if store.checks != 1 {
				t.Fatalf("%d lectures, attendu 1", store.checks)
			}
		})
	}
}
