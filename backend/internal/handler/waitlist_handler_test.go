package handler

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"strings"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

type fakeWaitlist struct {
	got []model.WaitlistRequest
	err error
}

func (f *fakeWaitlist) Add(_ context.Context, req model.WaitlistRequest) error {
	if f.err != nil {
		return f.err
	}
	f.got = append(f.got, req)
	return nil
}

func postWaitlist(t *testing.T, h *WaitlistHandler, body string) (int, map[string]any) {
	t.Helper()
	rec := httptest.NewRecorder()
	h.Join(rec, httptest.NewRequest(http.MethodPost, "/api/v1/waitlist", strings.NewReader(body)))
	var out map[string]any
	_ = json.Unmarshal(rec.Body.Bytes(), &out)
	return rec.Code, out
}

func TestWaitlistJoin(t *testing.T) {
	store := &fakeWaitlist{}
	h := NewWaitlistHandler(store)

	code, body := postWaitlist(t, h, `{"email":" Zoe@Example.be ","city":"Namur","locale":"NL","accept_privacy":true}`)
	if code != http.StatusAccepted || body["success"] != true {
		t.Fatalf("code %d body %v", code, body)
	}
	if len(store.got) != 1 || store.got[0].Email != "zoe@example.be" || store.got[0].Locale != "nl" || store.got[0].City != "Namur" {
		t.Fatalf("enregistre: %+v", store.got)
	}
}

func TestWaitlistJoinRejects(t *testing.T) {
	store := &fakeWaitlist{}
	h := NewWaitlistHandler(store)
	for _, c := range []struct {
		body string
		code int
	}{
		{`{`, http.StatusBadRequest},
		{`{"email":"zoe@example.be","city":"Namur"}`, http.StatusBadRequest},                    // pas de consentement
		{`{"email":"pas-un-mail","city":"Namur","accept_privacy":true}`, http.StatusBadRequest}, // e-mail
		{`{"email":"zoe@example.be","accept_privacy":true}`, http.StatusBadRequest},             // ville
		{`{"email":"zoe@example.be","city":"` + strings.Repeat("x", 5000) + `","accept_privacy":true}`, http.StatusBadRequest},
	} {
		if code, _ := postWaitlist(t, h, c.body); code != c.code {
			t.Errorf("%.60s: code %d, attendu %d", c.body, code, c.code)
		}
	}
	if len(store.got) != 0 {
		t.Fatalf("rien ne devait etre enregistre: %+v", store.got)
	}
}

func TestWaitlistHoneypot(t *testing.T) {
	store := &fakeWaitlist{}
	h := NewWaitlistHandler(store)
	// Meme reponse qu'un humain, mais rien n'est enregistre (meme invalide).
	code, _ := postWaitlist(t, h, `{"email":"bot@spam.example","city":"x","accept_privacy":true,"website":"http://spam"}`)
	if code != http.StatusAccepted || len(store.got) != 0 {
		t.Fatalf("code %d, enregistre %+v", code, store.got)
	}
}

func TestWaitlistStoreError(t *testing.T) {
	h := NewWaitlistHandler(&fakeWaitlist{err: errors.New("db down: zoe@example.be")})
	code, body := postWaitlist(t, h, `{"email":"zoe@example.be","city":"Namur","accept_privacy":true}`)
	if code != http.StatusInternalServerError {
		t.Fatalf("code %d", code)
	}
	if msg, _ := json.Marshal(body); strings.Contains(string(msg), "db down") {
		t.Fatalf("erreur interne renvoyee au client: %s", msg)
	}
}
