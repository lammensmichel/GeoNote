package handler

import (
	"context"
	"encoding/json"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/service"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

func TestGetZoneVersion(t *testing.T) {
	mem := zonewatch.NewMemory()
	h := NewMessageHandler(service.NewMessageService(nil, nil, nil, nil, mem))

	get := func(query string) (int, map[string]any) {
		rec := httptest.NewRecorder()
		h.GetZoneVersion(rec, httptest.NewRequest(http.MethodGet, "/api/v1/zone/version?"+query, nil))
		var body map[string]any
		_ = json.Unmarshal(rec.Body.Bytes(), &body)
		return rec.Code, body
	}

	for _, q := range []string{"", "lat=50.8", "lng=4.3", "lat=NaN&lng=4.3", "lat=91&lng=4.3", "lat=50.8&lng=abc"} {
		if code, _ := get(q); code != http.StatusBadRequest {
			t.Fatalf("%q: code %d, attendu 400", q, code)
		}
	}

	code, body := get("lat=50.8467&lng=4.3525")
	if code != http.StatusOK {
		t.Fatalf("code %d", code)
	}
	v0 := body["data"].(map[string]any)["version"].(float64)

	_ = mem.Bump(context.Background(), 50.8470, 4.3530)
	_, body = get("lat=50.8467&lng=4.3525&radius=500")
	if v := body["data"].(map[string]any)["version"].(float64); v == v0 {
		t.Fatal("la version n'a pas change apres un nouveau message proche")
	}
}
