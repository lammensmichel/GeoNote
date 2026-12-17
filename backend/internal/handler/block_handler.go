package handler

import (
	"errors"
	"net/http"

	"github.com/go-chi/chi/v5"
	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/service"
)

type BlockHandler struct {
	svc *service.BlockService
}

func NewBlockHandler(svc *service.BlockService) *BlockHandler {
	return &BlockHandler{svc: svc}
}

// Block handles POST /users/{id}/block.
func (h *BlockHandler) Block(w http.ResponseWriter, r *http.Request) {
	h.setBlocked(w, r, true)
}

// Unblock handles DELETE /users/{id}/block.
func (h *BlockHandler) Unblock(w http.ResponseWriter, r *http.Request) {
	h.setBlocked(w, r, false)
}

func (h *BlockHandler) setBlocked(w http.ResponseWriter, r *http.Request, blocked bool) {
	targetID := chi.URLParam(r, "id")
	userID := middleware.GetUserID(r.Context())
	if targetID == userID {
		WriteError(w, http.StatusBadRequest, "BLOCK_SELF", "Vous ne pouvez pas vous bloquer vous-meme")
		return
	}

	var err error
	if blocked {
		err = h.svc.Block(r.Context(), userID, targetID)
	} else {
		err = h.svc.Unblock(r.Context(), userID, targetID)
	}
	switch {
	case errors.Is(err, repository.ErrNotFound):
		WriteError(w, http.StatusNotFound, "NOT_FOUND", "Utilisateur introuvable")
	case errors.Is(err, service.ErrBlockSelf):
		WriteError(w, http.StatusBadRequest, "BLOCK_SELF", "Vous ne pouvez pas vous bloquer vous-meme")
	case err != nil:
		WriteError(w, http.StatusInternalServerError, "BLOCK_ERROR", "Erreur serveur")
	default:
		WriteJSON(w, http.StatusOK, map[string]interface{}{"user_id": targetID, "blocked": blocked})
	}
}

// List handles GET /me/blocks.
func (h *BlockHandler) List(w http.ResponseWriter, r *http.Request) {
	users, err := h.svc.ListBlocked(r.Context(), middleware.GetUserID(r.Context()))
	if err != nil {
		WriteError(w, http.StatusInternalServerError, "FETCH_ERROR", "Erreur serveur")
		return
	}
	WriteJSON(w, http.StatusOK, map[string]interface{}{"users": users, "count": len(users)})
}
