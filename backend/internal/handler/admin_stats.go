package handler

import (
	"context"
	"crypto/sha256"
	"crypto/subtle"
	"log"
	"net/http"
	"strings"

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
	// tokenSum : empreinte SHA-256 du jeton ; nil = route desactivee.
	tokenSum []byte
}

// NewAdminStatsHandler : un jeton vide ou plus court que minLen desactive la
// route (404 pour tout le monde, jamais de chiffres).
func NewAdminStatsHandler(store StatsStore, token string, minLen int) *AdminStatsHandler {
	h := &AdminStatsHandler{store: store}
	if token != "" && len(token) >= minLen {
		sum := sha256.Sum256([]byte(token))
		h.tokenSum = sum[:]
	}
	return h
}

// Enabled dit si un jeton valable est configure.
func (h *AdminStatsHandler) Enabled() bool { return h.tokenSum != nil }

// Get attend « GET » et « Authorization: Bearer <jeton> ». Autre methode,
// sans jeton configure, jeton absent ou faux : le 404 en texte brut de chi
// pour un chemin inconnu (la route est enregistree pour toutes les methodes,
// donc pas de 405 non plus : rien ne revele qu'elle existe).
// Les deux empreintes ont la meme longueur : la comparaison prend le meme
// temps quel que soit le jeton envoye.
func (h *AdminStatsHandler) Get(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Cache-Control", "no-store")
	if r.Method != http.MethodGet || !h.authorized(r) {
		http.NotFound(w, r)
		return
	}
	stats, err := h.store.AdminStats(r.Context())
	if err != nil {
		log.Printf("admin stats: %v", err)
		WriteError(w, http.StatusInternalServerError, "STATS_FAILED", "Statistiques indisponibles")
		return
	}
	WriteJSON(w, http.StatusOK, stats)
}

func (h *AdminStatsHandler) authorized(r *http.Request) bool {
	if h.tokenSum == nil {
		return false
	}
	auth := r.Header.Get("Authorization")
	const prefix = "Bearer "
	if len(auth) <= len(prefix) || !strings.EqualFold(auth[:len(prefix)], prefix) {
		return false
	}
	sum := sha256.Sum256([]byte(strings.TrimSpace(auth[len(prefix):])))
	return subtle.ConstantTimeCompare(sum[:], h.tokenSum) == 1
}
