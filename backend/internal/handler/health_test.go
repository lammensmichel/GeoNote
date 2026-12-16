package handler

import (
	"context"
	"encoding/json"
	"errors"
	"net/http"
	"net/http/httptest"
	"testing"
)

type fakeSchema string

func (f fakeSchema) Status(context.Context) string { return string(f) }

func TestHealthCheck(t *testing.T) {
	ok := func(context.Context) error { return nil }
	call := func(ping func(context.Context) error, schema SchemaChecker) (int, map[string]any) {
		rec := httptest.NewRecorder()
		healthCheck(ping, schema)(rec, httptest.NewRequest(http.MethodGet, "/api/v1/health", nil))
		var body map[string]any
		_ = json.Unmarshal(rec.Body.Bytes(), &body)
		return rec.Code, body
	}

	for _, s := range []string{"a_jour", "en_attente", "inconnu"} {
		code, body := call(ok, fakeSchema(s))
		data, _ := body["data"].(map[string]any)
		if code != http.StatusOK || data["status"] != "ok" || data["db"] != "connected" || data["schema"] != s {
			t.Fatalf("schema %q : code %d, body %v", s, code, body)
		}
	}

	if _, body := call(ok, nil); func() any { d, _ := body["data"].(map[string]any); return d["schema"] }() != "inconnu" {
		t.Fatalf("sans checker : %v", body)
	}

	code, body := call(func(context.Context) error { return errors.New("down") }, fakeSchema("a_jour"))
	if code != http.StatusServiceUnavailable {
		t.Fatalf("base injoignable : code %d", code)
	}
	if _, has := body["data"]; has {
		t.Fatalf("base injoignable : pas d'etat du schema attendu, %v", body)
	}
}
