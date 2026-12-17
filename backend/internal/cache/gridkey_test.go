package cache

import "testing"

func TestGridKeyUsesFullLowercaseUserID(t *testing.T) {
	a := GridKey(50.8467, 4.3525, 500, "8F14E45F-CEEA-467F-A0E6-3F8E2C6D5B1A")
	if want := "grid:50.847:4.353:500:8f14e45f-ceea-467f-a0e6-3f8e2c6d5b1a"; a != want {
		t.Fatalf("GridKey = %q, attendu %q", a, want)
	}
	// Two accounts sharing the first 8 characters must not share a key:
	// each one sees their own private messages.
	b := GridKey(50.8467, 4.3525, 500, "8f14e45f-0000-4000-8000-000000000000")
	if a == b {
		t.Fatalf("deux comptes partagent la cle %q", a)
	}
	if got := GridKey(50.8467, 4.3525, 500, ""); got != "grid:50.847:4.353:500:anon" {
		t.Fatalf("anonyme: %q", got)
	}
}

func TestWidenedGridKey(t *testing.T) {
	const uid = "8f14e45f-ceea-467f-a0e6-3f8e2c6d5b1a"
	got := WidenedGridKey(50.8467, 4.3525, 1000, uid)
	// "grid:" first (zone invalidation), user id last (per-user invalidation).
	if want := "grid:widen:50.847:4.353:1000:" + uid; got != want {
		t.Fatalf("WidenedGridKey = %q, attendu %q", got, want)
	}
	if got == GridKey(50.8467, 4.3525, 1000, uid) {
		t.Fatal("une recherche elargie partage la cle d'une recherche normale")
	}
}
