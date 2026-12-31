package handler

import (
	"errors"
	"net/http"
	"strconv"

	"github.com/go-chi/chi/v5"
	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/moderation"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/service"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

type MessageHandler struct {
	svc *service.MessageService
}

func NewMessageHandler(svc *service.MessageService) *MessageHandler {
	return &MessageHandler{svc: svc}
}

func (h *MessageHandler) GetNearby(w http.ResponseWriter, r *http.Request) {
	radius := parseInt(r, "radius", 1000)
	if radius > 1000 {
		radius = 1000
	}
	limit := parseInt(r, "limit", 50)
	if limit > 50 {
		limit = 50
	}

	// Missing or invalid = false: the search stays within radius.
	widen, _ := strconv.ParseBool(r.URL.Query().Get("widen"))

	q := model.NearbyQuery{
		Latitude:  parseFloat(r, "lat", 48.8566),
		Longitude: parseFloat(r, "lng", 2.3522),
		Radius:    radius,
		Limit:     limit,
		Sort:      r.URL.Query().Get("sort"),
		Hashtag:   r.URL.Query().Get("hashtag"),
		UserID:    middleware.GetUserID(r.Context()),
		Widen:     widen,
	}

	messages, usedRadius, err := h.svc.GetNearby(r.Context(), q)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "FETCH_ERROR", "Erreur serveur")
		return
	}

	if messages == nil {
		messages = []model.Message{}
	}

	WriteJSON(w, http.StatusOK, map[string]interface{}{
		"messages": messages,
		"count":    len(messages),
		"center":   map[string]float64{"lat": q.Latitude, "lng": q.Longitude},
		"radius":   usedRadius,
	})
}

func (h *MessageHandler) Create(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r.Context())

	var req model.CreateMessageRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}

	if errs := req.Validate(); len(errs) > 0 {
		WriteValidationError(w, errs)
		return
	}

	// Words are checked for every note; phone numbers and e-mail addresses
	// only for public ones (empty visibility = public), which anyone can read.
	public := req.Visibility == "" || req.Visibility == "public"
	if writeRefused(w, moderation.Check(req.Content, public)) {
		return
	}

	msg, err := h.svc.Create(r.Context(), userID, req)
	if errors.Is(err, repository.ErrBanned) {
		writeBanned(w)
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "CREATE_ERROR", "Erreur lors de la creation")
		return
	}

	WriteJSON(w, http.StatusCreated, msg)
}

func (h *MessageHandler) Delete(w http.ResponseWriter, r *http.Request) {
	messageID := chi.URLParam(r, "id")
	userID := middleware.GetUserID(r.Context())

	err := h.svc.Delete(r.Context(), messageID, userID)
	if errors.Is(err, repository.ErrNotFound) {
		WriteError(w, http.StatusNotFound, "NOT_FOUND", "Message introuvable ou non autorise")
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "DELETE_ERROR", "Erreur serveur")
		return
	}

	WriteJSON(w, http.StatusOK, map[string]string{"message": "Message supprime"})
}

func (h *MessageHandler) GetByUser(w http.ResponseWriter, r *http.Request) {
	userID := chi.URLParam(r, "id")
	viewerID := middleware.GetUserID(r.Context())

	messages, err := h.svc.GetByUser(r.Context(), userID, viewerID)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "FETCH_ERROR", "Erreur serveur")
		return
	}

	if messages == nil {
		messages = []model.Message{}
	}

	WriteJSON(w, http.StatusOK, map[string]interface{}{
		"messages": messages,
		"count":    len(messages),
	})
}

// GetByID handles GET /messages/{id} (OptionalAuth), used by shared links
// (#66). 404 for any note the caller may not see, whatever the reason.
func (h *MessageHandler) GetByID(w http.ResponseWriter, r *http.Request) {
	msg, err := h.svc.GetByID(r.Context(), chi.URLParam(r, "id"), middleware.GetUserID(r.Context()))
	if errors.Is(err, repository.ErrNotFound) {
		WriteError(w, http.StatusNotFound, "NOT_FOUND", "Message introuvable")
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "FETCH_ERROR", "Erreur serveur")
		return
	}
	WriteJSON(w, http.StatusOK, map[string]interface{}{"message": msg})
}

// UnlockMystery handles POST /messages/{id}/unlock
func (h *MessageHandler) UnlockMystery(w http.ResponseWriter, r *http.Request) {
	messageID := chi.URLParam(r, "id")
	userID := middleware.GetUserID(r.Context())

	var body struct {
		Latitude  float64 `json:"latitude"`
		Longitude float64 `json:"longitude"`
	}
	if err := DecodeJSON(r, &body); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}

	msg, unlocked, err := h.svc.UnlockMystery(r.Context(), messageID, userID, body.Latitude, body.Longitude)
	if errors.Is(err, repository.ErrNotFound) {
		WriteError(w, http.StatusNotFound, "NOT_FOUND", "Message introuvable")
		return
	}
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "UNLOCK_ERROR", "Erreur serveur")
		return
	}

	WriteJSON(w, http.StatusOK, map[string]interface{}{
		"message":  msg,
		"unlocked": unlocked,
	})
}

// GetHeatmap handles GET /heatmap
func (h *MessageHandler) GetHeatmap(w http.ResponseWriter, r *http.Request) {
	lat := parseFloat(r, "lat", 48.8566)
	lng := parseFloat(r, "lng", 2.3522)
	radius := parseInt(r, "radius", 1000)
	if radius > 5000 {
		radius = 5000
	}

	points, err := h.svc.GetHeatmap(r.Context(), lat, lng, radius)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "HEATMAP_ERROR", "Erreur serveur")
		return
	}
	if points == nil {
		points = []model.HeatmapPoint{}
	}

	WriteJSON(w, http.StatusOK, map[string]interface{}{
		"points": points,
		"count":  len(points),
	})
}

// GetZoneVersion handles GET /zone/version : l'appli l'appelle toutes les
// ~15 s et ne recharge la carte que si la version a change.
func (h *MessageHandler) GetZoneVersion(w http.ResponseWriter, r *http.Request) {
	lat, errLat := strconv.ParseFloat(r.URL.Query().Get("lat"), 64)
	lng, errLng := strconv.ParseFloat(r.URL.Query().Get("lng"), 64)
	// !(x >= a && x <= b) rejette aussi NaN.
	if errLat != nil || errLng != nil || !(lat >= -90 && lat <= 90) || !(lng >= -180 && lng <= 180) {
		WriteValidationError(w, map[string]string{"lat": "latitude et longitude requises"})
		return
	}
	radius := parseInt(r, "radius", zonewatch.MaxRadius)

	v, err := h.svc.ZoneVersion(r.Context(), lat, lng, radius)
	if err != nil {
		WriteError(w, http.StatusServiceUnavailable, "ZONE_VERSION_UNAVAILABLE", "Reessayer plus tard")
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	WriteJSON(w, http.StatusOK, map[string]int64{"version": v})
}

// GetLeaderboard handles GET /leaderboard
func (h *MessageHandler) GetLeaderboard(w http.ResponseWriter, r *http.Request) {
	lat := parseFloat(r, "lat", 48.8566)
	lng := parseFloat(r, "lng", 2.3522)
	radius := parseInt(r, "radius", 5000)
	limit := parseInt(r, "limit", 20)

	entries, err := h.svc.GetLeaderboard(r.Context(), lat, lng, radius, limit)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "LEADERBOARD_ERROR", "Erreur serveur")
		return
	}
	if entries == nil {
		entries = []model.LeaderboardEntry{}
	}

	WriteJSON(w, http.StatusOK, map[string]interface{}{
		"leaderboard": entries,
		"count":       len(entries),
	})
}

// DetectEvents handles GET /events
func (h *MessageHandler) DetectEvents(w http.ResponseWriter, r *http.Request) {
	lat := parseFloat(r, "lat", 48.8566)
	lng := parseFloat(r, "lng", 2.3522)
	radius := parseInt(r, "radius", 5000)
	if radius > 10000 {
		radius = 10000
	}

	events, err := h.svc.DetectEvents(r.Context(), lat, lng, radius)
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "EVENTS_ERROR", "Erreur serveur")
		return
	}
	if events == nil {
		events = []model.Event{}
	}

	WriteJSON(w, http.StatusOK, map[string]interface{}{
		"events": events,
		"count":  len(events),
	})
}

func parseFloat(r *http.Request, key string, fallback float64) float64 {
	v, err := strconv.ParseFloat(r.URL.Query().Get(key), 64)
	if err != nil {
		return fallback
	}
	return v
}

func parseInt(r *http.Request, key string, fallback int) int {
	v, err := strconv.Atoi(r.URL.Query().Get(key))
	if err != nil || v <= 0 {
		return fallback
	}
	return v
}
