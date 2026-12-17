package repository

import "testing"

func TestLooksLikeUUID(t *testing.T) {
	cases := map[string]bool{
		"8f14e45f-ceea-467f-a0e6-3f8e2c6d5b1a":  true,
		"8F14E45F-CEEA-467F-A0E6-3F8E2C6D5B1A":  true,
		"":                                      false,
		"pas-un-uuid":                           false,
		"8f14e45fceea467fa0e63f8e2c6d5b1a":      false,
		"8f14e45f-ceea-467f-a0e6-3f8e2c6d5b1g":  false,
		"8f14e45f-ceea-467f-a0e6+3f8e2c6d5b1a":  false,
		"8f14e45f-ceea-467f-a0e6-3f8e2c6d5b1a ": false,
	}
	for in, want := range cases {
		if got := looksLikeUUID(in); got != want {
			t.Errorf("looksLikeUUID(%q) = %v, attendu %v", in, got, want)
		}
	}
}
