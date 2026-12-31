package handler

import (
	"context"
	"log"
	"net/http"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// StatsStore lit les compteurs internes (repository.StatsRepo).
type StatsStore interface {
	AdminStats(ctx context.Context) (model.AdminStats, error)
}

// AdminStatsHandler sert GET /api/v1/admin/stats (#34) : quelques totaux
// pour la revue du directeur, proteges par un jeton (ADMIN_STATS_TOKEN).
type AdminStatsHandler struct {
	store StatsStore
	token adminToken
}

// NewAdminStatsHandler : un jeton vide ou plus court que minLen desactive la
// route (404 pour tout le monde, jamais de chiffres).
func NewAdminStatsHandler(store StatsStore, token string, minLen int) *AdminStatsHandler {
	return &AdminStatsHandler{store: store, token: newAdminToken(token, minLen)}
}

// Enabled dit si un jeton valable est configure.
func (h *AdminStatsHandler) Enabled() bool { return h.token.enabled() }

// Get attend « GET » et « Authorization: Bearer <jeton> ». Autre methode,
// sans jeton configure, jeton absent ou faux : le 404 en texte brut de chi
// pour un chemin inconnu (la route est enregistree pour toutes les methodes,
// donc pas de 405 non plus : rien ne revele qu'elle existe).
func (h *AdminStatsHandler) Get(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet || !h.token.authorized(r) {
		http.NotFound(w, r) // same headers as an unknown path
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	stats, err := h.store.AdminStats(r.Context())
	if err != nil {
		log.Printf("admin stats: %v", err)
		WriteError(w, http.StatusInternalServerError, "STATS_FAILED", "Statistiques indisponibles")
		return
	}
	WriteJSON(w, http.StatusOK, stats)
}
