package handler

import (
	"context"
	"errors"
	"log"
	"net/http"
	"regexp"

	"github.com/go-chi/chi/v5"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// ModerationService: the moderation tool (service.AdminModerationService).
type ModerationService interface {
	OpenReports(ctx context.Context) ([]model.AdminReport, error)
	Moderate(ctx context.Context, messageID, action string) error
}

// AdminReportsHandler serves the moderation tool (#89):
// GET /api/v1/admin/reports and POST /api/v1/admin/reports/{id}. Same token
// as /admin/stats (ADMIN_STATS_TOKEN): the same people review both.
type AdminReportsHandler struct {
	svc   ModerationService
	token adminToken
}

func NewAdminReportsHandler(svc ModerationService, token string, minLen int) *AdminReportsHandler {
	return &AdminReportsHandler{svc: svc, token: newAdminToken(token, minLen)}
}

// maxModerationBody: {"action":"delete"} is about 20 bytes.
const maxModerationBody = 1 << 10

var uuidRe = regexp.MustCompile(`^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$`)

// List answers GET with {"reports": [...]}. Any other method, no token
// configured, token missing or wrong: chi's plain 404 of an unknown path,
// as for /admin/stats.
func (h *AdminReportsHandler) List(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet || !h.token.authorized(r) {
		http.NotFound(w, r) // same headers as an unknown path
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	reports, err := h.svc.OpenReports(r.Context())
	if err != nil {
		log.Printf("admin reports: %v", err)
		WriteError(w, http.StatusInternalServerError, "REPORTS_FAILED", "Signalements indisponibles")
		return
	}
	WriteJSON(w, http.StatusOK, map[string]any{"reports": reports})
}

// Moderate answers POST {"action": "keep" | "hide" | "delete" | "ban"} for the
// note {id} (ban = its author, #89). Unknown note: 404 NOT_FOUND (in JSON: the
// caller has the token). ban of the GeoNote account: 409 OFFICIAL_ACCOUNT;
// keep of a note whose author is banned: 409 AUTHOR_BANNED.
// delete of a sponsored note: 409 CAMPAIGN_EXISTS (hide it instead: erasing
// it would erase the campaign row, a paid one maybe).
func (h *AdminReportsHandler) Moderate(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost || !h.token.authorized(r) {
		http.NotFound(w, r) // same headers as an unknown path
		return
	}
	w.Header().Set("Cache-Control", "no-store")
	messageID := chi.URLParam(r, "id")
	if !uuidRe.MatchString(messageID) {
		WriteError(w, http.StatusNotFound, "NOT_FOUND", "Note introuvable")
		return
	}
	r.Body = http.MaxBytesReader(w, r.Body, maxModerationBody)
	var req model.ModerationActionRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "Corps JSON invalide")
		return
	}
	if errs := req.Validate(); errs != nil {
		WriteValidationError(w, errs)
		return
	}
	err := h.svc.Moderate(r.Context(), messageID, req.Action)
	if errors.Is(err, repository.ErrNotFound) {
		WriteError(w, http.StatusNotFound, "NOT_FOUND", "Note introuvable")
		return
	}
	if errors.Is(err, repository.ErrOfficialAccount) {
		WriteError(w, http.StatusConflict, "OFFICIAL_ACCOUNT", "Le compte GeoNote ne peut pas être banni : masquez la note (hide)")
		return
	}
	if errors.Is(err, repository.ErrAuthorBanned) {
		WriteError(w, http.StatusConflict, "AUTHOR_BANNED", "L'auteur est banni : la note reste masquée")
		return
	}
	if errors.Is(err, repository.ErrHasCampaign) {
		WriteError(w, http.StatusConflict, "CAMPAIGN_EXISTS", "Note sponsorisée : masquez-la (hide), l'effacer supprimerait la campagne")
		return
	}
	if err != nil {
		log.Printf("admin moderate: %v", err)
		WriteError(w, http.StatusInternalServerError, "MODERATION_FAILED", "Action impossible")
		return
	}
	WriteJSON(w, http.StatusOK, map[string]string{"message_id": messageID, "action": req.Action})
}
