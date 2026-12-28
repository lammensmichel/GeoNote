package handler

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/go-chi/chi/v5"
)

// A refused text is answered before the service is called: nil services are
// enough, and a call that reached them would panic.
func TestCreateRefusesBlockedContent(t *testing.T) {
	h := NewMessageHandler(nil)
	cases := []struct {
		body, code string
	}{
		{`{"content":"Quel connard","latitude":50.8,"longitude":4.3}`, "CONTENT_NOT_ALLOWED"},
		{`{"content":"Quel connard","latitude":50.8,"longitude":4.3,"visibility":"private"}`, "CONTENT_NOT_ALLOWED"},
		{`{"content":"Appelle 0470 12 34 56","latitude":50.8,"longitude":4.3}`, "CONTACT_NOT_ALLOWED"},
		{`{"content":"moi@example.be","latitude":50.8,"longitude":4.3,"visibility":"public"}`, "CONTACT_NOT_ALLOWED"},
	}
	for _, c := range cases {
		rec := httptest.NewRecorder()
		h.Create(rec, httptest.NewRequest(http.MethodPost, "/api/v1/messages", strings.NewReader(c.body)))
		assertRefused(t, rec, c.code)
	}
}

func TestCommentRefusesBlockedContent(t *testing.T) {
	h := NewInteractionHandler(nil)
	for body, code := range map[string]string{
		`{"content":"kill yourself"}`:        "CONTENT_NOT_ALLOWED",
		`{"content":"+32 470 12 34 56 svp"}`: "CONTACT_NOT_ALLOWED",
	} {
		req := httptest.NewRequest(http.MethodPost, "/api/v1/messages/x/comments", strings.NewReader(body))
		rctx := chi.NewRouteContext()
		rctx.URLParams.Add("id", "00000000-0000-0000-0000-000000000000")
		req = req.WithContext(context.WithValue(req.Context(), chi.RouteCtxKey, rctx))
		rec := httptest.NewRecorder()
		h.AddComment(rec, req)
		assertRefused(t, rec, code)
	}
}

func assertRefused(t *testing.T, rec *httptest.ResponseRecorder, code string) {
	t.Helper()
	if rec.Code != http.StatusUnprocessableEntity {
		t.Fatalf("status %d, want 422 (%s)", rec.Code, rec.Body.String())
	}
	var body struct {
		Error struct {
			Code    string `json:"code"`
			Message string `json:"message"`
		} `json:"error"`
	}
	if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
		t.Fatal(err)
	}
	if body.Error.Code != code {
		t.Fatalf("code %q, want %q", body.Error.Code, code)
	}
	if strings.Contains(strings.ToLower(rec.Body.String()), "connard") {
		t.Fatal("the answer must not repeat the blocked word")
	}
}
