package handler

import (
	"net/http"

	"github.com/mimi6060/GeoNote/backend/internal/moderation"
)

// writeRefused answers 422 when moderation refuses a text (#88) and reports
// whether it did. The answer never says which word or number was found.
//   - CONTENT_NOT_ALLOWED: insult, threat or hate (moderation/words.go)
//   - CONTACT_NOT_ALLOWED: phone number or e-mail address
func writeRefused(w http.ResponseWriter, reason moderation.Reason) bool {
	switch reason {
	case moderation.Blocked:
		WriteError(w, http.StatusUnprocessableEntity, "CONTENT_NOT_ALLOWED",
			"Ce texte ne respecte pas les regles de GeoNote")
		return true
	case moderation.Contact:
		WriteError(w, http.StatusUnprocessableEntity, "CONTACT_NOT_ALLOWED",
			"Pas de numero de telephone ni d'adresse e-mail")
		return true
	}
	return false
}
