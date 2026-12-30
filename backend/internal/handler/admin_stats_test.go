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

type fakeStats struct {
	stats model.AdminStats
	err   error
	calls int
}

func (f *fakeStats) AdminStats(context.Context) (model.AdminStats, error) {
	f.calls++
	return f.stats, f.err
}

const testStatsToken = "0123456789abcdef0123456789abcdef"

func callStats(h *AdminStatsHandler, auth string) *httptest.ResponseRecorder {
	return callStatsMethod(h, http.MethodGet, auth)
}

func callStatsMethod(h *AdminStatsHandler, method, auth string) *httptest.ResponseRecorder {
	req := httptest.NewRequest(method, "/api/v1/admin/stats", nil)
	if auth != "" {
		req.Header.Set("Authorization", auth)
	}
	rec := httptest.NewRecorder()
	h.Get(rec, req)
	return rec
}

func TestAdminStatsDisabledWithoutToken(t *testing.T) {
	for _, tok := range []string{"", "trop-court"} {
		store := &fakeStats{}
		h := NewAdminStatsHandler(store, tok, 32)
		if h.Enabled() {
			t.Fatalf("jeton %q : la route ne doit pas etre active", tok)
		}
		for _, auth := range []string{"", "Bearer ", "Bearer " + tok} {
			if rec := callStats(h, auth); rec.Code != http.StatusNotFound {
				t.Fatalf("jeton %q, auth %q : code %d", tok, auth, rec.Code)
			}
		}
		if store.calls != 0 {
			t.Fatal("aucune requete en base sans jeton configure")
		}
	}
}

func TestAdminStatsRejectsWrongToken(t *testing.T) {
	store := &fakeStats{}
	h := NewAdminStatsHandler(store, testStatsToken, 32)
	for _, auth := range []string{
		"",
		testStatsToken, // sans « Bearer »
		"Basic " + testStatsToken,
		"Bearer " + testStatsToken[:31],
		"Bearer " + testStatsToken + "x",
		"Bearer " + strings.ToUpper(testStatsToken),
	} {
		rec := callStats(h, auth)
		if rec.Code != http.StatusNotFound {
			t.Fatalf("auth %q : code %d", auth, rec.Code)
		}
		if strings.Contains(rec.Body.String(), "inscrits") {
			t.Fatalf("auth %q : des chiffres dans la reponse", auth)
		}
		// Meme reponse qu'un chemin inconnu (texte brut de http.NotFound).
		if strings.TrimSpace(rec.Body.String()) != "404 page not found" {
			t.Fatalf("auth %q : corps %q", auth, rec.Body.String())
		}
	}
	for _, m := range []string{http.MethodPost, http.MethodHead, http.MethodDelete} {
		if rec := callStatsMethod(h, m, "Bearer "+testStatsToken); rec.Code != http.StatusNotFound {
			t.Fatalf("methode %s : code %d", m, rec.Code)
		}
	}
	if store.calls != 0 {
		t.Fatal("aucune requete en base avec un mauvais jeton")
	}
}

func TestAdminStatsOK(t *testing.T) {
	store := &fakeStats{stats: model.AdminStats{
		Inscrits: 12, Actifs7j: 5, MessagesVisibles: 40, Messages7j: 90,
		MessagesOfficiels: 30, ListeAttente: 77,
	}}
	h := NewAdminStatsHandler(store, testStatsToken, 32)
	for _, auth := range []string{"Bearer " + testStatsToken, "bearer " + testStatsToken + " "} {
		rec := callStats(h, auth)
		if rec.Code != http.StatusOK {
			t.Fatalf("auth %q : code %d", auth, rec.Code)
		}
		if rec.Header().Get("Cache-Control") != "no-store" {
			t.Fatal("Cache-Control: no-store attendu")
		}
		var body struct {
			Data map[string]int64 `json:"data"`
		}
		if err := json.Unmarshal(rec.Body.Bytes(), &body); err != nil {
			t.Fatal(err)
		}
		want := map[string]int64{
			"inscrits": 12, "actifs_7j": 5, "messages_visibles": 40, "messages_7j": 90,
			"messages_officiels": 30, "liste_attente": 77,
		}
		if len(body.Data) != len(want) {
			t.Fatalf("champs inattendus : %v", body.Data)
		}
		for k, v := range want {
			if body.Data[k] != v {
				t.Fatalf("%s = %d, attendu %d", k, body.Data[k], v)
			}
		}
	}
}

func TestAdminStatsStoreError(t *testing.T) {
	h := NewAdminStatsHandler(&fakeStats{err: errors.New("boom")}, testStatsToken, 32)
	rec := callStats(h, "Bearer "+testStatsToken)
	if rec.Code != http.StatusInternalServerError || strings.Contains(rec.Body.String(), "boom") {
		t.Fatalf("code %d, body %s", rec.Code, rec.Body.String())
	}
}
