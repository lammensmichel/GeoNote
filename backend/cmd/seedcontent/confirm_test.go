package main

import (
	"errors"
	"strings"
	"testing"
)

func TestConfirm(t *testing.T) {
	cases := []struct {
		name, in string
		want     error
	}{
		{"o", "o\n", nil},
		{"oui", "oui\n", nil},
		{"majuscules, espaces et CRLF", " OUI \r\n", nil},
		{"non", "n\n", errCancelled},
		{"ligne vide = non", "\n", errCancelled},
		{"autre mot", "ouistiti\n", errCancelled},
		{"seule la premiere ligne compte", "n\no\n", errCancelled},
		{"entree fermee", "", errNoAnswer},
		{"ligne coupee", "o", errNoAnswer},
	}
	for _, c := range cases {
		t.Run(c.name, func(t *testing.T) {
			var out strings.Builder
			if err := confirm(strings.NewReader(c.in), &out, "Importer ?"); !errors.Is(err, c.want) {
				t.Errorf("confirm(%q) = %v, attendu %v", c.in, err, c.want)
			}
			if !strings.HasPrefix(out.String(), "Importer ? [o/N] ") {
				t.Errorf("question affichee : %q", out.String())
			}
		})
	}
}
