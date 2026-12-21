package main

import (
	"time"

	"github.com/redis/go-redis/v9"

	"github.com/mimi6060/GeoNote/backend/internal/ratelimit"
)

const (
	ipRate       = 10              // requetes par seconde et par IP
	ipBurst      = 20              // pic autorise
	postCooldown = 5 * time.Second // delai entre deux messages d'un meme utilisateur

	// Liste d'attente : 10 inscriptions d'affilee par IP (un stand sur un
	// campus partage souvent une seule IP), puis 1 toutes les 30 s.
	waitlistRate  = 1.0 / 30
	waitlistBurst = 10 // cle IP gardee burst/rate + 1 s ≈ 5 min : dit dans internal/site/legal/waitlist.*.md
)

// newLimiters construit le limiteur par IP et l'anti-spam de creation de
// message. Avec Redis, la limite est commune a toutes les instances et
// retombe en memoire si Redis tombe ; sans Redis, elle est en memoire.
func newLimiters(client *redis.Client) (ip, post ratelimit.Limiter) {
	memIP := ratelimit.NewMemoryTokenBucket(ipRate, ipBurst)
	memPost := ratelimit.NewMemoryCooldown(postCooldown)
	if client == nil {
		return memIP, memPost
	}
	ip = ratelimit.WithFallback("rate-limit",
		ratelimit.NewRedisTokenBucket(client, "rl:ip:", ipRate, ipBurst), memIP)
	post = ratelimit.WithFallback("anti-spam",
		ratelimit.NewRedisCooldown(client, "spam:post:", postCooldown), memPost)
	return ip, post
}

// newWaitlistLimiter limite POST /waitlist par IP (anti-spam du site public).
func newWaitlistLimiter(client *redis.Client) ratelimit.Limiter {
	mem := ratelimit.NewMemoryTokenBucket(waitlistRate, waitlistBurst)
	if client == nil {
		return mem
	}
	return ratelimit.WithFallback("waitlist",
		ratelimit.NewRedisTokenBucket(client, "rl:waitlist:", waitlistRate, waitlistBurst), mem)
}
