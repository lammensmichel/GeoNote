package handler

import (
	"crypto/sha256"
	"crypto/subtle"
	"net/http"
	"strings"
)

// adminToken checks « Authorization: Bearer <jeton> » for the internal
// routes (/admin/stats #34, /admin/reports #89). Only the SHA-256 sum of the
// token is kept; nil = route disabled (404 for everyone).
type adminToken struct {
	sum []byte
}

// newAdminToken: an empty token or one shorter than minLen disables the route.
func newAdminToken(token string, minLen int) adminToken {
	if token == "" || len(token) < minLen {
		return adminToken{}
	}
	sum := sha256.Sum256([]byte(token))
	return adminToken{sum: sum[:]}
}

func (t adminToken) enabled() bool { return t.sum != nil }

// authorized: both sums have the same length, so the comparison takes the
// same time whatever token is sent.
func (t adminToken) authorized(r *http.Request) bool {
	if t.sum == nil {
		return false
	}
	auth := r.Header.Get("Authorization")
	const prefix = "Bearer "
	if len(auth) <= len(prefix) || !strings.EqualFold(auth[:len(prefix)], prefix) {
		return false
	}
	sum := sha256.Sum256([]byte(strings.TrimSpace(auth[len(prefix):])))
	return subtle.ConstantTimeCompare(sum[:], t.sum) == 1
}
