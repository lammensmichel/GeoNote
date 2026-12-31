package handler

import (
	"context"
	"errors"
	"log"
	"net/http"

	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// RulesStore records and reads the acceptance of the « Règles de GeoNote »
// (#88). *repository.UserRepo implements it; tests use a fake.
type RulesStore interface {
	AcceptRules(ctx context.Context, userID string) error
	// PublishState: rules accepted, account banned (#89); one read.
	PublishState(ctx context.Context, userID string) (accepted, banned bool, err error)
}

// RulesHandler serves POST /api/v1/me/rules.
type RulesHandler struct {
	store RulesStore
}

func NewRulesHandler(store RulesStore) *RulesHandler {
	return &RulesHandler{store: store}
}

// Accept records the acceptance of the rules the app has just shown. The
// app sends the version it showed: an older one is refused (409
// RULES_OUTDATED), so nobody accepts rules they have not seen.
func (h *RulesHandler) Accept(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r.Context())

	var req model.AcceptRulesRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}
	if req.Version == "" {
		WriteValidationError(w, map[string]string{"version": "requis"})
		return
	}
	if req.Version != model.RulesVersion {
		WriteError(w, http.StatusConflict, "RULES_OUTDATED", "Les regles ont change, relisez-les")
		return
	}

	err := h.store.AcceptRules(r.Context(), userID)
	if errors.Is(err, repository.ErrNotFound) {
		WriteError(w, http.StatusNotFound, "USER_NOT_FOUND", "Utilisateur introuvable")
		return
	}
	if err != nil {
		log.Printf("accept rules: %v", err)
		WriteError(w, http.StatusInternalServerError, "RULES_ERROR", "Erreur, reessayez plus tard")
		return
	}
	WriteJSON(w, http.StatusOK, map[string]any{
		"rules_accepted": true,
		"rules_version":  model.RulesVersion,
	})
}

// RequireRules refuses to publish a note or a comment: 403 ACCOUNT_BANNED
// for a banned account (#89, its old session token still works for
// reading), 403 RULES_NOT_ACCEPTED until the signed-in user has accepted the
// current rules. Placed before AntiSpam, so a refusal does not use up the
// post cooldown. One primary-key read per publication.
func RequireRules(store RulesStore) func(http.Handler) http.Handler {
	return func(next http.Handler) http.Handler {
		return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
			ok, banned, err := store.PublishState(r.Context(), middleware.GetUserID(r.Context()))
			if err != nil {
				log.Printf("rules check: %v", err)
				WriteError(w, http.StatusInternalServerError, "RULES_ERROR", "Erreur, reessayez plus tard")
				return
			}
			if banned {
				writeBanned(w)
				return
			}
			if !ok {
				WriteError(w, http.StatusForbidden, "RULES_NOT_ACCEPTED", "Acceptez les regles de GeoNote avant de publier")
				return
			}
			next.ServeHTTP(w, r)
		})
	}
}
