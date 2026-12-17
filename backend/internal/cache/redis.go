package cache

import (
	"context"
	"encoding/json"
	"fmt"
	"log"
	"strings"
	"time"

	"github.com/redis/go-redis/v9"
)

type RedisCache struct {
	client *redis.Client
	ttl    time.Duration
}

// NewRedisCache se connecte a Redis avec opts. Si opts est nil ou si Redis ne
// repond pas, le cache est desactive (l'API continue sans cache).
func NewRedisCache(opts *redis.Options, ttl time.Duration) *RedisCache {
	if opts == nil {
		log.Printf("[cache] Redis non configure, cache desactive")
		return &RedisCache{client: nil, ttl: ttl}
	}
	client := redis.NewClient(opts)

	ctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()

	if err := client.Ping(ctx).Err(); err != nil {
		log.Printf("[cache] Redis indisponible (%s), cache desactive: %v", opts.Addr, err)
		client.Close()
		return &RedisCache{client: nil, ttl: ttl}
	}

	log.Printf("[cache] connecte a Redis %s", opts.Addr)
	return &RedisCache{client: client, ttl: ttl}
}

// Client renvoie le client Redis, ou nil si Redis est indisponible.
// Il est partage avec les limiteurs (rate limit, anti-spam).
func (c *RedisCache) Client() *redis.Client {
	return c.client
}

// GridKey genere une cle de cache basee sur une grille.
// Arrondit lat/lng a 3 decimales (~111m) pour partager le cache entre requetes proches.
// Inclut l'id complet de l'utilisateur, en minuscules : chacun voit ses
// propres messages prives, deux comptes ne doivent jamais partager une cle.
func GridKey(lat, lng float64, radius int, userID string) string {
	uid := "anon"
	if userID != "" {
		uid = strings.ToLower(userID)
	}
	return fmt.Sprintf("grid:%.3f:%.3f:%d:%s", lat, lng, radius, uid)
}

// WidenedGridKey est la cle d'une recherche elargie : meme lieu et meme rayon
// demande, mais un autre resultat. Garde le prefixe "grid:" (InvalidateZone)
// et l'id de l'utilisateur en dernier, comme GridKey.
func WidenedGridKey(lat, lng float64, radius int, userID string) string {
	return strings.Replace(GridKey(lat, lng, radius, userID), "grid:", "grid:widen:", 1)
}

// Get recupere une valeur du cache et la deserialise.
func (c *RedisCache) Get(ctx context.Context, key string, dest interface{}) error {
	if c.client == nil {
		return fmt.Errorf("cache desactive")
	}

	val, err := c.client.Get(ctx, key).Result()
	if err != nil {
		return err
	}

	return json.Unmarshal([]byte(val), dest)
}

// Set serialise et stocke une valeur dans le cache.
func (c *RedisCache) Set(ctx context.Context, key string, value interface{}) error {
	if c.client == nil {
		return nil
	}

	data, err := json.Marshal(value)
	if err != nil {
		return err
	}

	return c.client.Set(ctx, key, data, c.ttl).Err()
}

// InvalidateZone supprime toutes les cles de cache "nearby:*".
// Appele apres creation/suppression d'un message.
func (c *RedisCache) InvalidateZone(ctx context.Context) {
	if c.client == nil {
		return
	}

	iter := c.client.Scan(ctx, 0, "grid:*", 100).Iterator()
	var keys []string
	for iter.Next(ctx) {
		keys = append(keys, iter.Val())
	}
	if len(keys) > 0 {
		c.client.Del(ctx, keys...)
	}
}

// InvalidateUser supprime les cles de cache "grid:*" d'un utilisateur
// (dernier segment = son id complet en minuscules, voir GridKey). Appele quand il
// bloque ou debloque quelqu'un : ce qu'il voit sur la carte change.
func (c *RedisCache) InvalidateUser(ctx context.Context, userID string) {
	// Ids come from the JWT or, after a successful DB call, from the URL;
	// still refuse anything that is not a plain UUID (the id ends up in a
	// SCAN pattern, where * ? [ would match other users' keys).
	if c == nil || c.client == nil || !isUUID(userID) {
		return
	}
	suffix := GridKey(0, 0, 0, userID)
	suffix = suffix[strings.LastIndex(suffix, ":"):]

	iter := c.client.Scan(ctx, 0, "grid:*"+suffix, 100).Iterator()
	var keys []string
	for iter.Next(ctx) {
		keys = append(keys, iter.Val())
	}
	if len(keys) > 0 {
		c.client.Del(ctx, keys...)
	}
}

// Close ferme la connexion Redis.
func (c *RedisCache) Close() error {
	if c.client == nil {
		return nil
	}
	return c.client.Close()
}

// isUUID reports whether s looks like a UUID (36 chars, hex and dashes).
func isUUID(s string) bool {
	if len(s) != 36 {
		return false
	}
	for i, r := range s {
		switch {
		case i == 8 || i == 13 || i == 18 || i == 23:
			if r != '-' {
				return false
			}
		case (r >= '0' && r <= '9') || (r >= 'a' && r <= 'f') || (r >= 'A' && r <= 'F'):
		default:
			return false
		}
	}
	return true
}
