package handler

import (
	"errors"
	"fmt"
	"net/http"
	"net/http/httptest"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/service"
)

func TestWriteNotVisible(t *testing.T) {
	rec := httptest.NewRecorder()
	if !writeNotVisible(rec, fmt.Errorf("like: %w", service.ErrNotVisible)) {
		t.Fatal("ErrNotVisible non reconnue")
	}
	if rec.Code != http.StatusNotFound {
		t.Fatalf("statut %d, attendu 404", rec.Code)
	}

	// A block answers exactly like an unknown note (#5): no hint it exists.
	rec = httptest.NewRecorder()
	if !writeNotVisible(rec, fmt.Errorf("comment: %w", service.ErrBlocked)) {
		t.Fatal("ErrBlocked non reconnue")
	}
	if rec.Code != http.StatusNotFound {
		t.Fatalf("statut %d pour un blocage, attendu 404", rec.Code)
	}

	for _, err := range []error{nil, errors.New("panne base")} {
		rec := httptest.NewRecorder()
		if writeNotVisible(rec, err) {
			t.Fatalf("%v traitee comme ErrNotVisible", err)
		}
	}
}
