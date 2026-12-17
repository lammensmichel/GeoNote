package cache

import (
	"context"
	"testing"

	"github.com/redis/go-redis/v9"
)

func TestIsUUID(t *testing.T) {
	for s, want := range map[string]bool{
		"11111111-2222-3333-4444-555555555555": true,
		"ABCDEF01-2222-3333-4444-555555555555": true,
		"abc":                                  false,
		"********-2222-3333-4444-555555555555": false,
		"11111111x2222-3333-4444-555555555555": false,
		"":                                     false,
	} {
		if got := isUUID(s); got != want {
			t.Errorf("isUUID(%q) = %v", s, got)
		}
	}
}

// A non-UUID id must be refused before any Redis call (it would end up in
// a SCAN pattern).
func TestInvalidateUserShortID(t *testing.T) {
	// Unreachable address: the guard must return before any Redis call.
	c := &RedisCache{client: redis.NewClient(&redis.Options{Addr: "127.0.0.1:1"})}
	defer c.Close()
	c.InvalidateUser(context.Background(), "abc")
	var nilCache *RedisCache
	nilCache.InvalidateUser(context.Background(), "abc")
}
