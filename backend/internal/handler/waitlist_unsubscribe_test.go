package handler

import (
	"context"
	"errors"
	"net/http"
	"net/http/httptest"
	"os"
	"strings"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

type fakeRemover struct {
	ids []string
	err error
}

func (f *fakeRemover) Remove(_ context.Context, id string) error {
	f.ids = append(f.ids, id)
	return f.err
}

func unsubscribe(t *testing.T, h *WaitlistUnsubscribeHandler, method, target, acceptLang string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequest(method, target, nil)
	if acceptLang != "" {
		req.Header.Set("Accept-Language", acceptLang)
	}
	rec := httptest.NewRecorder()
	h.Unsubscribe(rec, req)
	return rec
}

const testID = "3f2504e0-4f89-41d3-9a0c-0305e82c3301"

func TestUnsubscribeRemovesTheRow(t *testing.T) {
	for _, method := range []string{http.MethodGet, http.MethodPost} {
		store := &fakeRemover{}
		h := NewWaitlistUnsubscribeHandler(store)
		rec := unsubscribe(t, h, method, model.WaitlistUnsubscribePath+"?t="+strings.ToUpper(testID)+"&lang=nl", "")
		if rec.Code != http.StatusOK {
			t.Fatalf("%s: status = %d, want 200", method, rec.Code)
		}
		if len(store.ids) != 1 || store.ids[0] != testID {
			t.Errorf("%s: removed %v, want [%s]", method, store.ids, testID)
		}
		body := rec.Body.String()
		if !strings.Contains(body, `lang="nl"`) || !strings.Contains(body, "uitgeschreven") {
			t.Errorf("%s: page not in Dutch: %s", method, body)
		}
		if strings.Contains(body, testID) {
			t.Errorf("%s: the page shows the token", method)
		}
		hd := rec.Header()
		if hd.Get("Cache-Control") != "no-store" || hd.Get("Referrer-Policy") != "no-referrer" ||
			!strings.HasPrefix(hd.Get("Content-Type"), "text/html") || !strings.Contains(hd.Get("Content-Security-Policy"), "default-src 'none'") {
			t.Errorf("%s: headers = %v", method, hd)
		}
	}
}

func TestUnsubscribeSamePageForABadLink(t *testing.T) {
	store := &fakeRemover{}
	h := NewWaitlistUnsubscribeHandler(store)
	good := unsubscribe(t, h, http.MethodGet, model.WaitlistUnsubscribePath+"?t="+testID+"&lang=fr", "")
	store.ids = nil
	for _, q := range []string{"", "?t=", "?t=abc&lang=fr", "?t=" + testID + "x&lang=fr", "?t=%27%20OR%201%3D1%20--&lang=fr", "?lang=fr"} {
		rec := unsubscribe(t, h, http.MethodGet, model.WaitlistUnsubscribePath+q, "fr-BE")
		if rec.Code != http.StatusOK || rec.Body.String() != good.Body.String() {
			t.Errorf("%q: got %d %q, want the same page as a good link", q, rec.Code, rec.Body.String())
		}
	}
	if len(store.ids) != 0 {
		t.Errorf("a bad token reached the database: %v", store.ids)
	}
}

func TestUnsubscribeLanguage(t *testing.T) {
	h := NewWaitlistUnsubscribeHandler(&fakeRemover{})
	for _, c := range []struct{ query, accept, want string }{
		{"&lang=en", "", "unsubscribed"},
		{"&lang=xx", "nl-BE,nl;q=0.9", "uitgeschreven"},
		{"", "en-GB", "unsubscribed"},
		{"", "", "désinscrit"},
	} {
		rec := unsubscribe(t, h, http.MethodGet, model.WaitlistUnsubscribePath+"?t="+testID+c.query, c.accept)
		if !strings.Contains(rec.Body.String(), c.want) {
			t.Errorf("%q / %q: page %q, want %q", c.query, c.accept, rec.Body.String(), c.want)
		}
	}
}

func TestUnsubscribeDatabaseError(t *testing.T) {
	h := NewWaitlistUnsubscribeHandler(&fakeRemover{err: errors.New("db down")})
	rec := unsubscribe(t, h, http.MethodGet, model.WaitlistUnsubscribePath+"?t="+testID+"&lang=fr", "")
	if rec.Code != http.StatusInternalServerError {
		t.Fatalf("status = %d, want 500", rec.Code)
	}
	if body := rec.Body.String(); !strings.Contains(body, contactEmail) || strings.Contains(body, "db down") {
		t.Errorf("error page = %q", body)
	}
}

func TestUnsubscribeTextsComplete(t *testing.T) {
	for lang := range model.WaitlistLocales {
		tx, ok := unsubscribeTexts[lang]
		if !ok || tx.title == "" || tx.body == "" || tx.errTitle == "" || tx.errBody == "" {
			t.Errorf("texts for %q incomplete", lang)
		}
	}
	// same contact address as the legal texts of the site
	for _, lang := range []string{"fr", "nl", "en"} {
		data, err := os.ReadFile("../site/legal/privacy." + lang + ".md")
		if err != nil {
			t.Fatal(err)
		}
		if !strings.Contains(string(data), contactEmail) {
			t.Errorf("privacy.%s.md does not contain %s", lang, contactEmail)
		}
	}
}

// A mail app's one-click button (RFC 8058) posts a form body to the same link.
func TestUnsubscribeOneClickPost(t *testing.T) {
	store := &fakeRemover{}
	h := NewWaitlistUnsubscribeHandler(store)
	req := httptest.NewRequest(http.MethodPost, model.WaitlistUnsubscribePath+"?t="+testID+"&lang=en",
		strings.NewReader("List-Unsubscribe=One-Click"))
	req.Header.Set("Content-Type", "application/x-www-form-urlencoded")
	rec := httptest.NewRecorder()
	h.Unsubscribe(rec, req)
	if rec.Code != http.StatusOK || len(store.ids) != 1 || rec.Header().Get("Location") != "" {
		t.Errorf("status %d, removed %v, location %q", rec.Code, store.ids, rec.Header().Get("Location"))
	}
}
