package firebaseauth

import (
	"context"
	"crypto/rand"
	"crypto/rsa"
	"crypto/x509"
	"crypto/x509/pkix"
	"encoding/json"
	"encoding/pem"
	"errors"
	"math/big"
	"net/http"
	"net/http/httptest"
	"strings"
	"sync/atomic"
	"testing"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

const testProject = "geonote-test"

type testKeys struct {
	priv  *rsa.PrivateKey
	other *rsa.PrivateKey // not published: a token signed with it must fail
	srv   *httptest.Server
	hits  atomic.Int32
}

func newTestKeys(t *testing.T) *testKeys {
	t.Helper()
	tk := &testKeys{}
	var err error
	if tk.priv, err = rsa.GenerateKey(rand.Reader, 2048); err != nil {
		t.Fatal(err)
	}
	if tk.other, err = rsa.GenerateKey(rand.Reader, 2048); err != nil {
		t.Fatal(err)
	}
	tmpl := &x509.Certificate{
		SerialNumber: big.NewInt(1),
		Subject:      pkix.Name{CommonName: "test"},
		NotBefore:    time.Now().Add(-time.Hour),
		NotAfter:     time.Now().Add(time.Hour),
	}
	der, err := x509.CreateCertificate(rand.Reader, tmpl, tmpl, &tk.priv.PublicKey, tk.priv)
	if err != nil {
		t.Fatal(err)
	}
	certPEM := string(pem.EncodeToMemory(&pem.Block{Type: "CERTIFICATE", Bytes: der}))
	tk.srv = httptest.NewServer(http.HandlerFunc(func(w http.ResponseWriter, _ *http.Request) {
		tk.hits.Add(1)
		w.Header().Set("Cache-Control", "public, max-age=3600, must-revalidate, no-transform")
		_ = json.NewEncoder(w).Encode(map[string]string{"kid1": certPEM})
	}))
	t.Cleanup(tk.srv.Close)
	return tk
}

func (tk *testKeys) verifier(now time.Time) *Verifier {
	v := NewVerifier(testProject)
	v.certsURL = tk.srv.URL
	v.now = func() time.Time { return now }
	return v
}

func validClaims(now time.Time) jwt.MapClaims {
	return jwt.MapClaims{
		"iss":            "https://securetoken.google.com/" + testProject,
		"aud":            testProject,
		"sub":            "firebase-uid-1",
		"iat":            now.Add(-time.Minute).Unix(),
		"exp":            now.Add(time.Hour).Unix(),
		"auth_time":      now.Add(-2 * time.Minute).Unix(),
		"email":          "Alice@Example.com",
		"email_verified": true,
		"name":           "Alice Martin",
		"firebase":       map[string]any{"sign_in_provider": "google.com"},
	}
}

func sign(t *testing.T, key *rsa.PrivateKey, kid string, c jwt.MapClaims) string {
	t.Helper()
	tok := jwt.NewWithClaims(jwt.SigningMethodRS256, c)
	tok.Header["kid"] = kid
	s, err := tok.SignedString(key)
	if err != nil {
		t.Fatal(err)
	}
	return s
}

func TestVerifyValidToken(t *testing.T) {
	tk := newTestKeys(t)
	now := time.Now()
	v := tk.verifier(now)

	id, err := v.Verify(context.Background(), sign(t, tk.priv, "kid1", validClaims(now)))
	if err != nil {
		t.Fatalf("valid token refused: %v", err)
	}
	want := Identity{UID: "firebase-uid-1", Email: "alice@example.com", EmailVerified: true, Name: "Alice Martin", Provider: "google.com",
		AuthTime: time.Unix(now.Add(-2*time.Minute).Unix(), 0)}
	if *id != want {
		t.Fatalf("got %+v, want %+v", *id, want)
	}

	// The keys are cached according to Cache-Control.
	if _, err := v.Verify(context.Background(), sign(t, tk.priv, "kid1", validClaims(now))); err != nil {
		t.Fatal(err)
	}
	if n := tk.hits.Load(); n != 1 {
		t.Fatalf("keys fetched %d times, want 1 (cache)", n)
	}
}

func TestVerifyRejects(t *testing.T) {
	tk := newTestKeys(t)
	now := time.Now()

	with := func(k string, val any) jwt.MapClaims {
		c := validClaims(now)
		if val == nil {
			delete(c, k)
		} else {
			c[k] = val
		}
		return c
	}

	tests := []struct {
		name  string
		token func() string
	}{
		{"wrong audience", func() string { return sign(t, tk.priv, "kid1", with("aud", "other-project")) }},
		{"wrong issuer", func() string {
			return sign(t, tk.priv, "kid1", with("iss", "https://securetoken.google.com/other-project"))
		}},
		{"expired", func() string { return sign(t, tk.priv, "kid1", with("exp", now.Add(-5*time.Minute).Unix())) }},
		{"no exp", func() string { return sign(t, tk.priv, "kid1", with("exp", nil)) }},
		{"issued in the future", func() string { return sign(t, tk.priv, "kid1", with("iat", now.Add(10*time.Minute).Unix())) }},
		{"no iat", func() string { return sign(t, tk.priv, "kid1", with("iat", nil)) }},
		{"empty sub", func() string { return sign(t, tk.priv, "kid1", with("sub", "")) }},
		{"auth_time in the future", func() string {
			return sign(t, tk.priv, "kid1", with("auth_time", now.Add(10*time.Minute).Unix()))
		}},
		{"no auth_time", func() string { return sign(t, tk.priv, "kid1", with("auth_time", nil)) }},
		{"bad signature (unknown key, known kid)", func() string { return sign(t, tk.other, "kid1", validClaims(now)) }},
		{"unknown kid", func() string { return sign(t, tk.priv, "kid-unknown", validClaims(now)) }},
		{"HS256 instead of RS256", func() string {
			tok := jwt.NewWithClaims(jwt.SigningMethodHS256, validClaims(now))
			tok.Header["kid"] = "kid1"
			s, _ := tok.SignedString([]byte("secret"))
			return s
		}},
		{"tampered payload", func() string {
			good := sign(t, tk.priv, "kid1", validClaims(now))
			evil := sign(t, tk.other, "kid1", with("sub", "someone-else"))
			// header + payload of evil, signature of good
			e, g := strings.Split(evil, "."), strings.Split(good, ".")
			return e[0] + "." + e[1] + "." + g[2]
		}},
		{"garbage", func() string { return "not.a.jwt" }},
		{"empty", func() string { return "" }},
	}

	for _, tc := range tests {
		t.Run(tc.name, func(t *testing.T) {
			v := tk.verifier(now)
			_, err := v.Verify(context.Background(), tc.token())
			if !errors.Is(err, ErrInvalidToken) {
				t.Fatalf("got %v, want ErrInvalidToken", err)
			}
		})
	}
}

func TestVerifyLeeway(t *testing.T) {
	tk := newTestKeys(t)
	now := time.Now()
	c := validClaims(now)
	c["exp"] = now.Add(-30 * time.Second).Unix() // just expired, within the margin
	c["iat"] = now.Add(30 * time.Second).Unix()  // clock slightly ahead
	if _, err := tk.verifier(now).Verify(context.Background(), sign(t, tk.priv, "kid1", c)); err != nil {
		t.Fatalf("small clock skew must be tolerated: %v", err)
	}
}

func TestMaxAge(t *testing.T) {
	if got := maxAge("public, max-age=19302, must-revalidate"); got != 19302*time.Second {
		t.Fatalf("got %v", got)
	}
	if got := maxAge("no-cache"); got != defaultKeysTTL {
		t.Fatalf("got %v", got)
	}
}
