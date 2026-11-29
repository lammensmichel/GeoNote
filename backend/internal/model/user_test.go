package model

import "testing"

func TestRegisterValidateConsent(t *testing.T) {
	r := RegisterRequest{Username: "alice_test", Email: "a@example.test", Password: "password123"}
	errs := r.Validate()
	if errs["accept_terms"] == "" || errs["age_confirmed"] == "" {
		t.Fatalf("les deux cases doivent etre obligatoires: %v", errs)
	}
	r.AcceptTerms, r.AgeConfirmed = true, true
	if errs := r.Validate(); len(errs) != 0 {
		t.Fatalf("requete valide refusee: %v", errs)
	}
}
