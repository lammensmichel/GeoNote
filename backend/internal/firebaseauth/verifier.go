// Package firebaseauth verifies Firebase Authentication ID tokens without the
// Firebase Admin SDK, following
// https://firebase.google.com/docs/auth/admin/verify-id-tokens#verify_id_tokens_using_a_third-party_jwt_library
package firebaseauth

import (
	"context"
	"crypto/rsa"
	"crypto/x509"
	"encoding/json"
	"encoding/pem"
	"errors"
	"fmt"
	"io"
	"net/http"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/golang-jwt/jwt/v5"
)

// CertsURL publishes the public keys that sign Firebase ID tokens.
const CertsURL = "https://www.googleapis.com/robot/v1/metadata/x509/securetoken@system.gserviceaccount.com"

const (
	// leeway tolerates small clock differences between Google and us.
	leeway = time.Minute
	// defaultKeysTTL is used when the response has no usable max-age.
	defaultKeysTTL = time.Hour
	// minRefetch avoids hammering Google when a token names an unknown key.
	minRefetch = time.Minute
	maxUIDLen  = 128
)

// ErrInvalidToken wraps every reason a token is refused.
var ErrInvalidToken = errors.New("jeton Firebase invalide")

// Identity is what GeoNote keeps from a verified token.
type Identity struct {
	UID           string
	Email         string
	EmailVerified bool
	Name          string
	// Provider is firebase.sign_in_provider, e.g. "google.com".
	Provider string
	// AuthTime is when the user last signed in with the provider (not
	// when the token was refreshed): used to require a recent sign-in.
	AuthTime time.Time
}

type claims struct {
	Email         string `json:"email"`
	EmailVerified bool   `json:"email_verified"`
	Name          string `json:"name"`
	AuthTime      *int64 `json:"auth_time"`
	Firebase      struct {
		SignInProvider string `json:"sign_in_provider"`
	} `json:"firebase"`
	jwt.RegisteredClaims
}

// Verifier checks Firebase ID tokens for one Firebase project. Safe for
// concurrent use.
type Verifier struct {
	projectID string
	certsURL  string
	client    *http.Client
	now       func() time.Time

	mu        sync.Mutex
	keys      map[string]*rsa.PublicKey
	expires   time.Time
	fetchedAt time.Time
}

// NewVerifier returns a verifier for the given Firebase project ID.
func NewVerifier(projectID string) *Verifier {
	return &Verifier{
		projectID: projectID,
		certsURL:  CertsURL,
		client:    &http.Client{Timeout: 5 * time.Second},
		now:       time.Now,
	}
}

// Verify checks the token signature (RS256, Google keys), iss, aud, exp,
// iat, sub and auth_time, and returns the identity it carries.
func (v *Verifier) Verify(ctx context.Context, idToken string) (*Identity, error) {
	if idToken == "" {
		return nil, fmt.Errorf("%w: vide", ErrInvalidToken)
	}
	var c claims
	parser := jwt.NewParser(
		jwt.WithValidMethods([]string{"RS256"}),
		jwt.WithAudience(v.projectID),
		jwt.WithIssuer("https://securetoken.google.com/"+v.projectID),
		jwt.WithExpirationRequired(),
		jwt.WithIssuedAt(),
		jwt.WithLeeway(leeway),
		jwt.WithTimeFunc(v.now),
	)
	_, err := parser.ParseWithClaims(idToken, &c, func(t *jwt.Token) (interface{}, error) {
		kid, _ := t.Header["kid"].(string)
		if kid == "" {
			return nil, errors.New("kid manquant")
		}
		return v.key(ctx, kid)
	})
	if err != nil {
		return nil, fmt.Errorf("%w: %v", ErrInvalidToken, err)
	}

	now := v.now()
	if c.IssuedAt == nil {
		return nil, fmt.Errorf("%w: iat manquant", ErrInvalidToken)
	}
	if c.Subject == "" || len(c.Subject) > maxUIDLen {
		return nil, fmt.Errorf("%w: sub invalide", ErrInvalidToken)
	}
	if c.AuthTime == nil || time.Unix(*c.AuthTime, 0).After(now.Add(leeway)) {
		return nil, fmt.Errorf("%w: auth_time invalide", ErrInvalidToken)
	}

	return &Identity{
		UID:           c.Subject,
		Email:         strings.ToLower(strings.TrimSpace(c.Email)),
		EmailVerified: c.EmailVerified,
		Name:          strings.TrimSpace(c.Name),
		Provider:      c.Firebase.SignInProvider,
		AuthTime:      time.Unix(*c.AuthTime, 0),
	}, nil
}

// key returns the public key named kid, refreshing the cache when it has
// expired (Cache-Control max-age) or when kid is unknown.
func (v *Verifier) key(ctx context.Context, kid string) (*rsa.PublicKey, error) {
	v.mu.Lock()
	defer v.mu.Unlock()

	now := v.now()
	if v.keys == nil || !now.Before(v.expires) {
		if err := v.refresh(ctx, now); err != nil {
			if v.keys == nil {
				return nil, err
			}
			// Google unreachable: keep the previous keys (they stay valid
			// for days) and try again a little later.
			v.expires = now.Add(minRefetch)
		}
	}
	if k, ok := v.keys[kid]; ok {
		return k, nil
	}
	// Google rotated its keys before our cache expired.
	if now.Sub(v.fetchedAt) >= minRefetch {
		if err := v.refresh(ctx, now); err != nil {
			return nil, err
		}
		if k, ok := v.keys[kid]; ok {
			return k, nil
		}
	}
	return nil, errors.New("cle de signature inconnue")
}

// refresh downloads the keys. Called with v.mu held.
func (v *Verifier) refresh(ctx context.Context, now time.Time) error {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, v.certsURL, nil)
	if err != nil {
		return err
	}
	resp, err := v.client.Do(req)
	if err != nil {
		return fmt.Errorf("cles Firebase indisponibles: %w", err)
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return fmt.Errorf("cles Firebase indisponibles: HTTP %d", resp.StatusCode)
	}
	body, err := io.ReadAll(io.LimitReader(resp.Body, 1<<20))
	if err != nil {
		return err
	}
	var pems map[string]string
	if err := json.Unmarshal(body, &pems); err != nil {
		return fmt.Errorf("cles Firebase illisibles: %w", err)
	}
	keys := make(map[string]*rsa.PublicKey, len(pems))
	for kid, p := range pems {
		k, err := parseCert(p)
		if err != nil {
			return fmt.Errorf("cle Firebase %q: %w", kid, err)
		}
		keys[kid] = k
	}
	if len(keys) == 0 {
		return errors.New("aucune cle Firebase")
	}
	v.keys = keys
	v.fetchedAt = now
	v.expires = now.Add(maxAge(resp.Header.Get("Cache-Control")))
	return nil
}

func parseCert(p string) (*rsa.PublicKey, error) {
	block, _ := pem.Decode([]byte(p))
	if block == nil {
		return nil, errors.New("PEM invalide")
	}
	cert, err := x509.ParseCertificate(block.Bytes)
	if err != nil {
		return nil, err
	}
	k, ok := cert.PublicKey.(*rsa.PublicKey)
	if !ok {
		return nil, errors.New("cle non RSA")
	}
	return k, nil
}

// maxAge reads max-age from a Cache-Control header.
func maxAge(cacheControl string) time.Duration {
	for _, part := range strings.Split(cacheControl, ",") {
		part = strings.TrimSpace(part)
		if v, ok := strings.CutPrefix(part, "max-age="); ok {
			if s, err := strconv.Atoi(v); err == nil && s > 0 {
				return time.Duration(s) * time.Second
			}
		}
	}
	return defaultKeysTTL
}
