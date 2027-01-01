package handler

import (
	"context"
	"html"
	"log"
	"net/http"
	"strings"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/site"
)

// WaitlistRemover efface une ligne de la liste d'attente par son id
// (repository.WaitlistRepo).
type WaitlistRemover interface {
	Remove(ctx context.Context, id string) error
}

type WaitlistUnsubscribeHandler struct {
	store WaitlistRemover
}

func NewWaitlistUnsubscribeHandler(store WaitlistRemover) *WaitlistUnsubscribeHandler {
	return &WaitlistUnsubscribeHandler{store: store}
}

// Unsubscribe gere GET et POST /api/v1/waitlist/unsubscribe?t=<id>&lang=
// (#109) : le lien de l'e-mail de lancement efface la ligne en un clic, sans
// connexion. POST sert au bouton « Se desinscrire » des messageries
// (List-Unsubscribe-Post, RFC 8058). Un apercu de lien automatique qui
// ouvrirait le lien efface aussi l'adresse : ce n'est pas grave, la liste
// entiere est effacee juste apres l'envoi (cmd/waitlist purge).
//
// La page est la meme que le lien soit valide, deja utilise ou invente : elle
// ne revele jamais qui est sur la liste, et ne montre pas l'adresse.
func (h *WaitlistUnsubscribeHandler) Unsubscribe(w http.ResponseWriter, r *http.Request) {
	lang := r.URL.Query().Get("lang")
	if !model.WaitlistLocales[lang] {
		lang = site.PreferredLang(r.Header.Get("Accept-Language"))
	}
	t := unsubscribeTexts[lang]
	token := strings.ToLower(strings.TrimSpace(r.URL.Query().Get("t")))
	if model.ValidWaitlistToken(token) {
		if err := h.store.Remove(r.Context(), token); err != nil {
			// jamais le jeton ni l'adresse dans ce message (le journal des
			// requetes, lui, montre l'adresse appelee : le jeton y reste jusqu'a
			// l'effacement de la liste, il ne sert plus a rien une fois utilise)
			log.Printf("waitlist unsubscribe: %v", err)
			writeUnsubscribePage(w, http.StatusInternalServerError, lang, t.errTitle, t.errBody)
			return
		}
	}
	writeUnsubscribePage(w, http.StatusOK, lang, t.title, t.body)
}

type unsubscribeText struct {
	title, body, errTitle, errBody string
}

var unsubscribeTexts = map[string]unsubscribeText{
	"fr": {
		title:    "Vous êtes désinscrit(e)",
		body:     "Si votre adresse était sur la liste d'attente de GeoNote, elle est effacée. Vous ne recevrez plus d'e-mail de notre part.",
		errTitle: "Désinscription impossible pour l'instant",
		errBody:  "Réessayez dans quelques minutes, ou écrivez à " + contactEmail + " et nous effacerons votre adresse.",
	},
	"nl": {
		title:    "Je bent uitgeschreven",
		body:     "Als je adres op de wachtlijst van GeoNote stond, is het gewist. Je krijgt geen e-mails meer van ons.",
		errTitle: "Uitschrijven lukt nu niet",
		errBody:  "Probeer het over een paar minuten opnieuw, of schrijf naar " + contactEmail + " en we wissen je adres.",
	},
	"en": {
		title:    "You are unsubscribed",
		body:     "If your address was on the GeoNote waiting list, it has been erased. You will not get any more e-mails from us.",
		errTitle: "Unsubscribing is not possible right now",
		errBody:  "Try again in a few minutes, or write to " + contactEmail + " and we will erase your address.",
	},
}

// contactEmail : meme adresse que les textes legaux (internal/site/legal).
const contactEmail = "geonote.belgique@gmail.com"

// unsubscribeCSP : page sans script, sans style ni ressource.
const unsubscribeCSP = "default-src 'none'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'"

func writeUnsubscribePage(w http.ResponseWriter, status int, lang, title, body string) {
	h := w.Header()
	h.Set("Content-Type", "text/html; charset=utf-8")
	h.Set("Content-Security-Policy", unsubscribeCSP)
	h.Set("Cache-Control", "no-store")
	h.Set("Referrer-Policy", "no-referrer") // le jeton est dans l'adresse
	h.Set("X-Robots-Tag", "noindex")
	w.WriteHeader(status)
	_, _ = w.Write([]byte("<!DOCTYPE html>\n<html lang=\"" + lang + "\"><head><meta charset=\"utf-8\">" +
		"<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">" +
		"<meta name=\"robots\" content=\"noindex\"><title>GeoNote — " + html.EscapeString(title) + "</title></head>" +
		"<body><main><h1>" + html.EscapeString(title) + "</h1><p>" + html.EscapeString(body) + "</p></main></body></html>\n"))
}
