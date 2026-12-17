package handler

import (
	"context"
	"log"
	"net/http"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// WaitlistStore enregistre une inscription (repository.WaitlistRepo).
type WaitlistStore interface {
	Add(ctx context.Context, req model.WaitlistRequest) error
}

type WaitlistHandler struct {
	store WaitlistStore
}

func NewWaitlistHandler(store WaitlistStore) *WaitlistHandler {
	return &WaitlistHandler{store: store}
}

// maxWaitlistBody : un formulaire valide fait bien moins de 1 Ko.
const maxWaitlistBody = 4 << 10

// Join gere POST /api/v1/waitlist (public, limite par IP).
// Body : {"email", "city", "locale", "accept_privacy", "website"}.
// Reponse identique (202) pour une nouvelle adresse, une adresse deja
// inscrite ou un robot : on ne revele pas qui est sur la liste.
func (h *WaitlistHandler) Join(w http.ResponseWriter, r *http.Request) {
	r.Body = http.MaxBytesReader(w, r.Body, maxWaitlistBody)
	var req model.WaitlistRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}
	if req.IsBot() {
		writeWaitlistOK(w)
		return
	}
	req.Normalize()
	if errs := req.Validate(); len(errs) > 0 {
		WriteValidationError(w, errs)
		return
	}
	if err := h.store.Add(r.Context(), req); err != nil {
		log.Printf("waitlist: %v", err) // jamais l'adresse dans les journaux
		WriteError(w, http.StatusInternalServerError, "WAITLIST_FAILED", "Inscription impossible, reessayez plus tard")
		return
	}
	writeWaitlistOK(w)
}

func writeWaitlistOK(w http.ResponseWriter) {
	WriteJSON(w, http.StatusAccepted, map[string]bool{"joined": true})
}
