package handler

import (
	"context"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/go-chi/chi/v5"
	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/service"
)

// Blocking yourself is refused before any database call (the service has
// no repository here: reaching it would panic).
func TestBlockSelfIsRefused(t *testing.T) {
	h := NewBlockHandler(service.NewBlockService(nil, nil))
	const me = "11111111-1111-1111-1111-111111111111"

	for _, method := range []string{http.MethodPost, http.MethodDelete} {
		rctx := chi.NewRouteContext()
		rctx.URLParams.Add("id", me)
		ctx := context.WithValue(context.Background(), chi.RouteCtxKey, rctx)
		ctx = context.WithValue(ctx, middleware.UserIDKey, me)
		req := httptest.NewRequest(method, "/api/v1/users/"+me+"/block", nil).WithContext(ctx)

		rec := httptest.NewRecorder()
		if method == http.MethodPost {
			h.Block(rec, req)
		} else {
			h.Unblock(rec, req)
		}
		if rec.Code != http.StatusBadRequest {
			t.Fatalf("%s: code %d, attendu 400", method, rec.Code)
		}
	}
}
