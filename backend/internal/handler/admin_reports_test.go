package handler

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/go-chi/chi/v5"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

type fakeModeration struct {
	reports []model.AdminReport
	err     error
	calls   []string
}

func (f *fakeModeration) OpenReports(context.Context) ([]model.AdminReport, error) {
	f.calls = append(f.calls, "list")
	return f.reports, f.err
}

func (f *fakeModeration) Moderate(_ context.Context, id, action string) error {
	f.calls = append(f.calls, id+":"+action)
	return f.err
}

const testNoteID = "0b6f3c2e-9d1a-4c5e-8f00-123456789abc"

func reportsRouter(h *AdminReportsHandler) http.Handler {
	r := chi.NewRouter()
	r.HandleFunc("/api/v1/admin/reports", h.List)
	r.HandleFunc("/api/v1/admin/reports/{id}", h.Moderate)
	return r
}

func callReports(h *AdminReportsHandler, method, path, auth, body string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(method, path, strings.NewReader(body))
	if auth != "" {
		req.Header.Set("Authorization", auth)
	}
	rec := httptest.NewRecorder()
	reportsRouter(h).ServeHTTP(rec, req)
	return rec
}

// unknownPath: what chi answers for a path nobody registered.
func unknownPath() *httptest.ResponseRecorder {
	rec := httptest.NewRecorder()
	chi.NewRouter().ServeHTTP(rec, httptest.NewRequest(http.MethodGet, "/api/v1/admin/xyz", nil))
	return rec
}

func TestAdminReportsHiddenWithoutGoodToken(t *testing.T) {
	for _, tok := range []string{"", "trop-court", testStatsToken} {
		svc := &fakeModeration{}
		h := NewAdminReportsHandler(svc, tok, 32)
		for _, auth := range []string{"", "Bearer ", "Bearer trop-court", "Bearer " + testStatsToken + "x", testStatsToken} {
			for _, c := range []struct{ method, path string }{
				{http.MethodGet, "/api/v1/admin/reports"},
				{http.MethodPost, "/api/v1/admin/reports/" + testNoteID},
			} {
				rec := callReports(h, c.method, c.path, auth, `{"action":"delete"}`)
				if rec.Code != http.StatusNotFound || strings.TrimSpace(rec.Body.String()) != "404 page not found" {
					t.Fatalf("token %q auth %q %s: %d %q", tok, auth, c.path, rec.Code, rec.Body.String())
				}
				if len(rec.Header()) != len(unknownPath().Header()) || rec.Header().Get("Cache-Control") != "" {
					t.Fatalf("headers %v differ from an unknown path %v", rec.Header(), unknownPath().Header())
				}
			}
		}
		if len(svc.calls) != 0 {
			t.Fatalf("token %q: service called %v", tok, svc.calls)
		}
	}
}

func TestAdminReportsWrongMethodIs404(t *testing.T) {
	svc := &fakeModeration{}
	h := NewAdminReportsHandler(svc, testStatsToken, 32)
	auth := "Bearer " + testStatsToken
	if rec := callReports(h, http.MethodPost, "/api/v1/admin/reports", auth, ""); rec.Code != http.StatusNotFound {
		t.Fatalf("POST list: %d", rec.Code)
	}
	if rec := callReports(h, http.MethodGet, "/api/v1/admin/reports/"+testNoteID, auth, ""); rec.Code != http.StatusNotFound {
		t.Fatalf("GET action: %d", rec.Code)
	}
	if len(svc.calls) != 0 {
		t.Fatalf("service called %v", svc.calls)
	}
}

func TestAdminReportsList(t *testing.T) {
	svc := &fakeModeration{reports: []model.AdminReport{{MessageID: testNoteID, Content: "x", Reports: 2, Urgent: true}}}
	h := NewAdminReportsHandler(svc, testStatsToken, 32)
	rec := callReports(h, http.MethodGet, "/api/v1/admin/reports", "Bearer "+testStatsToken, "")
	if rec.Code != http.StatusOK || rec.Header().Get("Cache-Control") != "no-store" {
		t.Fatalf("code %d, headers %v", rec.Code, rec.Header())
	}
	var body struct {
		Data struct {
			Reports []map[string]any `json:"reports"`
		} `json:"data"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if len(body.Data.Reports) != 1 || body.Data.Reports[0]["message_id"] != testNoteID || body.Data.Reports[0]["urgent"] != true {
		t.Fatalf("body %s", rec.Body.String())
	}
	for _, k := range []string{"email", "latitude", "longitude", "location", "reporter_id"} {
		if _, ok := body.Data.Reports[0][k]; ok {
			t.Fatalf("field %q must never be in the answer", k)
		}
	}

	svc.err = errors.New("db down")
	if rec := callReports(h, http.MethodGet, "/api/v1/admin/reports", "Bearer "+testStatsToken, ""); rec.Code != http.StatusInternalServerError || strings.Contains(rec.Body.String(), "db down") {
		t.Fatalf("error: %d %s", rec.Code, rec.Body.String())
	}
}

func TestAdminReportsModerate(t *testing.T) {
	auth := "Bearer " + testStatsToken
	path := "/api/v1/admin/reports/" + testNoteID
	cases := []struct {
		name, path, body string
		err              error
		code             int
		call             bool
	}{
		{"keep", path, `{"action":"keep"}`, nil, http.StatusOK, true},
		{"hide", path, `{"action":"hide"}`, nil, http.StatusOK, true},
		{"delete", path, `{"action":"delete"}`, nil, http.StatusOK, true},
		{"ban", path, `{"action":"ban"}`, nil, http.StatusOK, true},
		{"unknown action", path, `{"action":"bannir"}`, nil, http.StatusBadRequest, false},
		{"ban official", path, `{"action":"ban"}`, repository.ErrOfficialAccount, http.StatusConflict, true},
		{"keep banned author", path, `{"action":"keep"}`, repository.ErrAuthorBanned, http.StatusConflict, true},
		{"no action", path, `{}`, nil, http.StatusBadRequest, false},
		{"bad json", path, `{`, nil, http.StatusBadRequest, false},
		{"too big", path, `{"action":"keep","x":"` + strings.Repeat("a", 2000) + `"}`, nil, http.StatusBadRequest, false},
		{"bad id", "/api/v1/admin/reports/not-a-uuid", `{"action":"keep"}`, nil, http.StatusNotFound, false},
		{"sponsored", path, `{"action":"delete"}`, repository.ErrHasCampaign, http.StatusConflict, true},
		{"gone", path, `{"action":"hide"}`, repository.ErrNotFound, http.StatusNotFound, true},
		{"db error", path, `{"action":"hide"}`, errors.New("boom"), http.StatusInternalServerError, true},
	}
	for _, c := range cases {
		svc := &fakeModeration{err: c.err}
		h := NewAdminReportsHandler(svc, testStatsToken, 32)
		rec := callReports(h, http.MethodPost, c.path, auth, c.body)
		if rec.Code != c.code {
			t.Errorf("%s: code %d, want %d (%s)", c.name, rec.Code, c.code, rec.Body.String())
		}
		if (len(svc.calls) == 1) != c.call {
			t.Errorf("%s: calls %v", c.name, svc.calls)
		}
		if strings.Contains(rec.Body.String(), "boom") {
			t.Errorf("%s: internal error leaked", c.name)
		}
	}
}
