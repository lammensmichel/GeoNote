package config

import (
	"errors"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/joho/godotenv"
	"github.com/redis/go-redis/v9"
)

// Valeurs par defaut reservees au developpement local. En production
// (Deployed), Validate refuse de demarrer si elles sont encore utilisees.
const (
	defaultDatabaseURL = "postgres://geonote:geonote@localhost:5432/geonote?sslmode=disable"
	defaultJWTSecret   = "dev-secret-change-me"
	defaultDBMaxConns  = 10
	// Sur Vercel, chaque instance a son propre pool : on reste petit.
	deployedDBMaxConns = 5
	minJWTSecretLen    = 32
)

// Secrets d'exemple deja publies dans le depot : jamais acceptes en production.
var knownWeakSecrets = map[string]bool{
	defaultJWTSecret:          true,
	"change-me-in-production": true,
	"change-me":               true,
}

// Origines autorisees en developpement (appli Flutter web lancee en local).
var devCORSOrigins = []string{"http://localhost:*", "http://127.0.0.1:*"}

type Config struct {
	// Deployed est vrai sur Vercel (VERCEL=1) ou si APP_ENV=production.
	// Les valeurs de developpement y sont refusees (voir Validate).
	Deployed bool
	// DBMaxConns : connexions max du pool par instance (DB_MAX_CONNS).
	// Sur Vercel, chaque instance a son propre pool : garder une petite valeur.
	DBMaxConns int
	// CORSAllowedOrigins : origines du navigateur autorisees a appeler l'API
	// (appli web, page d'accueil). Localhost n'est ajoute qu'en developpement.
	CORSAllowedOrigins []string
	Port               string
	DatabaseURL        string
	JWTSecret          string
	JWTExpiry          time.Duration
	RedisURL           string
	RedisAddr          string
	RedisPassword      string
	RedisDB            int
	CacheTTL           time.Duration
	// TrustedIPHeader : en-tete ecrit par le proxy devant l'API et donnant
	// l'IP du client (ex. "X-Real-IP" sur Vercel). Vide = on garde RemoteAddr.
	TrustedIPHeader string
	// FirebaseProjectID : projet Firebase dont on accepte les jetons
	// (POST /auth/firebase). Vide = connexion externe desactivee (503).
	FirebaseProjectID string
	// SiteEnabled : sert la page d'accueil publique sur / (SITE_ENABLED).
	// Actif par defaut en local ; en production seulement avec SITE_ENABLED=1,
	// une fois les textes legaux publies.
	SiteEnabled bool
	// AutoMigrate : au demarrage, applique les migrations additives qui
	// manquent (internal/dbmigrate). Actif par defaut seulement en
	// production : sur Vercel, VERCEL_ENV=production (jamais une preview
	// de branche, qui peut partager la base mais porte du code non relu).
	// AUTO_MIGRATE=0 le coupe, AUTO_MIGRATE=1 l'active ailleurs (aussi sur
	// une preview Vercel si la variable vaut pour « All Environments » :
	// ne jamais la poser a 1 sur Vercel, docs/migrations.md).
	AutoMigrate bool
	// AutoPurge : l'API efface elle-meme, au plus une fois par 24 h, les
	// messages expires depuis plus de 30 jours (secours du workflow
	// purge-expired-prod, #4 ; internal/service/retention.go). Meme regle
	// que AutoMigrate : actif par defaut seulement en production, jamais
	// sur une preview ; AUTO_PURGE=0 le coupe.
	AutoPurge bool
	// AdminStatsToken : jeton de GET /api/v1/admin/stats (ADMIN_STATS_TOKEN,
	// pose dans Vercel, jamais dans le depot). Vide ou trop court (moins de
	// MinAdminStatsTokenLen caracteres) = route inexistante (404).
	AdminStatsToken string
}

// MinAdminStatsTokenLen : un jeton plus court est ignore (trop facile a deviner).
const MinAdminStatsTokenLen = 32

func Load() *Config {
	_ = godotenv.Load()

	expiry, err := time.ParseDuration(getEnv("JWT_EXPIRY", "24h"))
	if err != nil {
		expiry = 24 * time.Hour
	}

	cacheTTL, err2 := time.ParseDuration(getEnv("CACHE_TTL", "10s"))
	if err2 != nil {
		cacheTTL = 10 * time.Second
	}

	redisDB, _ := strconv.Atoi(getEnv("REDIS_DB", "0"))

	appEnv := strings.ToLower(getEnv("APP_ENV", ""))
	deployed := getEnv("VERCEL", "") != "" || appEnv == "production" || appEnv == "prod"

	poolDefault := defaultDBMaxConns
	if deployed {
		poolDefault = deployedDBMaxConns
	}
	dbMaxConns, err3 := strconv.Atoi(getEnv("DB_MAX_CONNS", strconv.Itoa(poolDefault)))
	if err3 != nil || dbMaxConns < 1 {
		dbMaxConns = poolDefault
	}

	origins := splitList(getEnv("CORS_ALLOWED_ORIGINS", ""))
	if !deployed {
		origins = append(append([]string{}, devCORSOrigins...), origins...)
	}

	return &Config{
		Deployed:           deployed,
		DBMaxConns:         dbMaxConns,
		CORSAllowedOrigins: origins,
		Port:               getEnv("PORT", "8080"),
		DatabaseURL:        getEnv("DATABASE_URL", defaultDatabaseURL),
		JWTSecret:          getEnv("JWT_SECRET", defaultJWTSecret),
		JWTExpiry:          expiry,
		// Upstash via le Marketplace Vercel peut fournir l'URL sous KV_URL.
		RedisURL:          getEnv("REDIS_URL", getEnv("KV_URL", "")),
		RedisAddr:         getEnv("REDIS_ADDR", "localhost:6379"),
		RedisPassword:     getEnv("REDIS_PASSWORD", ""),
		RedisDB:           redisDB,
		CacheTTL:          cacheTTL,
		TrustedIPHeader:   getEnv("TRUSTED_IP_HEADER", ""),
		FirebaseProjectID: strings.TrimSpace(getEnv("FIREBASE_PROJECT_ID", "")),
		SiteEnabled:       siteEnabled(getEnv("SITE_ENABLED", ""), deployed),
		AutoMigrate:       boolSetting(getEnv("AUTO_MIGRATE", ""), isProductionDeploy(deployed)),
		AutoPurge:         boolSetting(getEnv("AUTO_PURGE", ""), isProductionDeploy(deployed)),
		AdminStatsToken:   strings.TrimSpace(getEnv("ADMIN_STATS_TOKEN", "")),
	}
}

// Validate verifie qu'aucune valeur de developpement n'est utilisee en
// production : un secret JWT connu permettrait a n'importe qui de fabriquer
// un jeton valide pour n'importe quel compte.
func (c *Config) Validate() error {
	var errs []error
	for _, o := range c.CORSAllowedOrigins {
		if strings.Contains(o, "*") && (c.Deployed || !isDevOrigin(o)) {
			errs = append(errs, fmt.Errorf("CORS_ALLOWED_ORIGINS: joker interdit (%q), lister les domaines exacts", o))
		}
	}
	if !c.Deployed {
		return errors.Join(errs...)
	}
	if knownWeakSecrets[c.JWTSecret] || len(c.JWTSecret) < minJWTSecretLen {
		errs = append(errs, fmt.Errorf("JWT_SECRET absent ou trop faible (%d caracteres minimum, aleatoire)", minJWTSecretLen))
	}
	if c.DatabaseURL == defaultDatabaseURL {
		errs = append(errs, errors.New("DATABASE_URL absente (URL Neon attendue)"))
	}
	return errors.Join(errs...)
}

// PoolConfig renvoie la configuration du pool PostgreSQL.
// Reglages pensés pour Vercel + Neon : peu de connexions par instance, aucune
// connexion gardee au repos (Neon peut alors se mettre en veille), et des
// connexions renouvelees regulierement.
func (c *Config) PoolConfig() (*pgxpool.Config, error) {
	pc, err := pgxpool.ParseConfig(c.DatabaseURL)
	if err != nil {
		// Ne pas inclure l'URL : elle contient le mot de passe.
		return nil, errors.New("DATABASE_URL invalide")
	}
	pc.MaxConns = int32(c.DBMaxConns)
	pc.MinConns = 0
	pc.MaxConnIdleTime = time.Minute
	pc.MaxConnLifetime = 30 * time.Minute
	pc.HealthCheckPeriod = 30 * time.Second
	pc.ConnConfig.ConnectTimeout = 10 * time.Second
	return pc, nil
}

func isDevOrigin(o string) bool {
	for _, d := range devCORSOrigins {
		if o == d {
			return true
		}
	}
	return false
}

// splitList decoupe une liste separee par des virgules, sans elements vides.
func splitList(s string) []string {
	var out []string
	for _, p := range strings.Split(s, ",") {
		if p = strings.TrimSpace(p); p != "" {
			out = append(out, strings.TrimSuffix(p, "/"))
		}
	}
	return out
}

// RedisOptions renvoie les options de connexion a Redis.
// REDIS_URL (ex. "rediss://default:motdepasse@hote:6379", format fourni par
// Upstash, TLS compris) est prioritaire sur REDIS_ADDR / REDIS_PASSWORD / REDIS_DB.
func (c *Config) RedisOptions() (*redis.Options, error) {
	if c.RedisURL != "" {
		opts, err := redis.ParseURL(c.RedisURL)
		if err != nil {
			// Ne pas inclure l'URL : elle contient le mot de passe.
			return nil, fmt.Errorf("REDIS_URL/KV_URL invalide")
		}
		return withFastTimeouts(opts), nil
	}
	if c.Deployed && isLocalRedisAddr(c.RedisAddr) {
		// En production il n'y a pas de Redis local : le dire clairement
		// plutot que d'essayer localhost:6379. Un REDIS_ADDR distant
		// (ex. redis:6379 hors Vercel) reste accepte.
		return nil, fmt.Errorf("REDIS_URL/KV_URL absente")
	}
	return withFastTimeouts(&redis.Options{
		Addr:     c.RedisAddr,
		Password: c.RedisPassword,
		DB:       c.RedisDB,
	}), nil
}

// isLocalRedisAddr indique une adresse Redis sur la machine elle-meme
// (la valeur par defaut de developpement).
func isLocalRedisAddr(addr string) bool {
	host := addr
	if i := strings.LastIndex(addr, ":"); i >= 0 {
		host = addr[:i]
	}
	host = strings.Trim(host, "[]")
	return host == "" || host == "localhost" || host == "127.0.0.1" || host == "::1"
}

// withFastTimeouts evite qu'un Redis lent bloque les requetes HTTP.
// Sans ContextTimeoutEnabled, go-redis ignore l'echeance du contexte et
// attend ReadTimeout (3 s par defaut) a chaque commande.
func withFastTimeouts(o *redis.Options) *redis.Options {
	o.ContextTimeoutEnabled = true
	o.DialTimeout = time.Second
	o.ReadTimeout = 500 * time.Millisecond
	o.WriteTimeout = 500 * time.Millisecond
	o.MaxRetries = 1
	return o
}

func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}

// siteEnabled lit SITE_ENABLED (1/true/yes ou 0/false/no) ; vide = actif en
// local, inactif une fois deploye.
func siteEnabled(v string, deployed bool) bool {
	return boolSetting(v, !deployed)
}

// isProductionDeploy : sur Vercel, seulement le deploiement de production
// (pas les previews ni le developpement) ; ailleurs, le mode deploye.
func isProductionDeploy(deployed bool) bool {
	if getEnv("VERCEL", "") != "" {
		return getEnv("VERCEL_ENV", "") == "production"
	}
	return deployed
}

// boolSetting lit un interrupteur (1/0, true/false, yes/no, on/off) ;
// vide ou inconnu = def.
func boolSetting(v string, def bool) bool {
	switch strings.ToLower(strings.TrimSpace(v)) {
	case "1", "true", "yes", "on":
		return true
	case "0", "false", "no", "off":
		return false
	}
	return def
}
