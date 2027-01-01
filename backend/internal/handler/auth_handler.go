package handler

import (
	"errors"
	"log"
	"net/http"

	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/service"
)

type AuthHandler struct {
	svc *service.AuthService
}

func NewAuthHandler(svc *service.AuthService) *AuthHandler {
	return &AuthHandler{svc: svc}
}

func (h *AuthHandler) Register(w http.ResponseWriter, r *http.Request) {
	var req model.RegisterRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}

	if errs := req.Validate(); len(errs) > 0 {
		WriteValidationError(w, errs)
		return
	}

	resp, err := h.svc.Register(r.Context(), req)
	switch {
	case err == nil:
	case errors.Is(err, repository.ErrUserExists):
		WriteError(w, http.StatusConflict, "USER_EXISTS", "Email ou pseudo deja utilise")
		return
	case errors.Is(err, service.ErrConsentRequired):
		WriteError(w, http.StatusBadRequest, "CONSENT_REQUIRED", "Acceptez les conditions et confirmez avoir 16 ans ou plus")
		return
	default:
		// Ne jamais renvoyer l'erreur brute (details de la base).
		log.Printf("register: %v", err)
		WriteError(w, http.StatusInternalServerError, "REGISTER_FAILED", "Inscription impossible, reessayez plus tard")
		return
	}

	WriteJSON(w, http.StatusCreated, resp)
}

func (h *AuthHandler) Login(w http.ResponseWriter, r *http.Request) {
	var req model.LoginRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}

	if errs := req.Validate(); len(errs) > 0 {
		WriteValidationError(w, errs)
		return
	}

	resp, err := h.svc.Login(r.Context(), req)
	if errors.Is(err, service.ErrAccountBanned) {
		writeBanned(w)
		return
	}
	if err != nil {
		WriteError(w, http.StatusUnauthorized, "LOGIN_FAILED", err.Error())
		return
	}

	WriteJSON(w, http.StatusOK, resp)
}

// FirebaseLogin handles POST /api/v1/auth/firebase: sign-in with a
// Firebase ID token (Google today). Body: {"id_token", "accept_terms",
// "age_confirmed", "username"}; consent and a chosen username are only
// required when an account is created.
// Same response as Login.
func (h *AuthHandler) FirebaseLogin(w http.ResponseWriter, r *http.Request) {
	if !h.svc.FirebaseEnabled() {
		WriteError(w, http.StatusServiceUnavailable, "EXTERNAL_AUTH_DISABLED", "Connexion externe non configuree")
		return
	}

	var req model.FirebaseLoginRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}
	if errs := req.Validate(); len(errs) > 0 {
		WriteValidationError(w, errs)
		return
	}

	resp, err := h.svc.FirebaseLogin(r.Context(), req)
	switch {
	case err == nil:
		WriteJSON(w, http.StatusOK, resp)
	case errors.Is(err, service.ErrExternalAuthDisabled):
		WriteError(w, http.StatusServiceUnavailable, "EXTERNAL_AUTH_DISABLED", "Connexion externe non configuree")
	case errors.Is(err, service.ErrInvalidExternalToken):
		log.Printf("firebase login: %v", err)
		WriteError(w, http.StatusUnauthorized, "INVALID_TOKEN", "Connexion refusee, reessayez")
	case errors.Is(err, service.ErrAccountBanned):
		writeBanned(w)
	case errors.Is(err, service.ErrConsentRequired):
		WriteError(w, http.StatusBadRequest, "CONSENT_REQUIRED", "Acceptez les conditions et confirmez avoir 16 ans ou plus")
	case errors.Is(err, service.ErrUsernameRequired):
		WriteError(w, http.StatusBadRequest, "USERNAME_REQUIRED", "Choisissez un pseudo")
	case errors.Is(err, service.ErrUsernameTaken):
		WriteError(w, http.StatusConflict, "USERNAME_TAKEN", "Ce pseudo est deja pris")
	case errors.Is(err, service.ErrExternalEmailMissing):
		WriteError(w, http.StatusBadRequest, "EMAIL_REQUIRED", "Votre compte ne fournit pas d'adresse e-mail")
	case errors.Is(err, service.ErrExternalEmailInUse):
		WriteError(w, http.StatusConflict, "EMAIL_IN_USE", "Un compte GeoNote existe deja avec cet e-mail : connectez-vous avec votre mot de passe")
	default:
		log.Printf("firebase login: %v", err)
		WriteError(w, http.StatusInternalServerError, "LOGIN_FAILED", "Connexion impossible, reessayez plus tard")
	}
}

func (h *AuthHandler) Me(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r.Context())
	user, err := h.svc.GetUser(r.Context(), userID)
	if err != nil {
		WriteError(w, http.StatusNotFound, "USER_NOT_FOUND", "Utilisateur introuvable")
		return
	}
	WriteJSON(w, http.StatusOK, user)
}

// DeleteAccount handles DELETE /api/v1/me: permanently deletes the
// authenticated user's account and all their data (GDPR right to erasure).
// Body: {"password": "..."} or, for an account without password,
// {"id_token": "..."} from a Google sign-in made less than 5 minutes ago.
func (h *AuthHandler) DeleteAccount(w http.ResponseWriter, r *http.Request) {
	userID := middleware.GetUserID(r.Context())

	var req model.DeleteAccountRequest
	if err := DecodeJSON(r, &req); err != nil {
		WriteError(w, http.StatusBadRequest, "INVALID_JSON", "JSON invalide")
		return
	}
	if errs := req.Validate(); len(errs) > 0 {
		WriteValidationError(w, errs)
		return
	}

	var err error
	if req.IDToken != "" {
		err = h.svc.DeleteAccountWithToken(r.Context(), userID, req.IDToken)
	} else {
		err = h.svc.DeleteAccount(r.Context(), userID, req.Password)
	}
	switch {
	case err == nil:
		WriteJSON(w, http.StatusOK, map[string]bool{"deleted": true})
	case errors.Is(err, service.ErrWrongPassword):
		WriteError(w, http.StatusUnauthorized, "WRONG_PASSWORD", "Mot de passe incorrect")
	case errors.Is(err, service.ErrExternalAuthDisabled):
		WriteError(w, http.StatusServiceUnavailable, "EXTERNAL_AUTH_DISABLED", "Connexion externe non configuree")
	case errors.Is(err, service.ErrInvalidExternalToken):
		log.Printf("delete account: %v", err)
		WriteError(w, http.StatusUnauthorized, "INVALID_TOKEN", "Confirmation refusee, reessayez")
	case errors.Is(err, service.ErrReauthRequired):
		WriteError(w, http.StatusUnauthorized, "REAUTH_REQUIRED", "Reconnectez-vous avec Google pour confirmer")
	case errors.Is(err, service.ErrWrongExternalAccount):
		WriteError(w, http.StatusForbidden, "WRONG_ACCOUNT", "Ce compte Google n'est pas celui de ce compte GeoNote")
	case errors.Is(err, service.ErrUserNotFound):
		WriteError(w, http.StatusNotFound, "USER_NOT_FOUND", "Utilisateur introuvable")
	default:
		log.Printf("delete account: %v", err)
		WriteError(w, http.StatusInternalServerError, "DELETE_FAILED", "Suppression impossible, reessayez plus tard")
	}
}

// writeBanned: 403 ACCOUNT_BANNED, for sign-in and publication (#89).
func writeBanned(w http.ResponseWriter) {
	WriteError(w, http.StatusForbidden, "ACCOUNT_BANNED", "Ce compte a été suspendu pour non-respect des règles de GeoNote")
}
