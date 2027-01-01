package main

import (
	"context"
	"log"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/go-chi/chi/v5"
	chimw "github.com/go-chi/chi/v5/middleware"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/config"
	"github.com/mimi6060/GeoNote/backend/internal/dbmigrate"
	"github.com/mimi6060/GeoNote/backend/internal/firebaseauth"
	"github.com/mimi6060/GeoNote/backend/internal/handler"
	"github.com/mimi6060/GeoNote/backend/internal/middleware"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/service"
	"github.com/mimi6060/GeoNote/backend/internal/site"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
	"github.com/mimi6060/GeoNote/backend/migrations"
)

func main() {
	cfg := config.Load()
	if err := cfg.Validate(); err != nil {
		log.Fatalf("configuration invalide:\n%v", err)
	}

	// ---- Database (PostgreSQL + PostGIS) ----
	poolCfg, err := cfg.PoolConfig()
	if err != nil {
		log.Fatalf("connexion DB impossible: %v", err)
	}
	pool, err := pgxpool.NewWithConfig(context.Background(), poolCfg)
	if err != nil {
		log.Fatalf("connexion DB impossible: %v", err)
	}
	defer pool.Close()

	pingCtx, cancelPing := context.WithTimeout(context.Background(), 15*time.Second)
	err = pool.Ping(pingCtx)
	cancelPing()
	if err != nil {
		log.Fatalf("ping DB echoue: %v", err)
	}
	log.Printf("connecte a PostgreSQL + PostGIS (pool max %d)", cfg.DBMaxConns)

	// ---- Migrations additives qui manquent (secours de migrate-prod, #72) ----
	if cfg.AutoMigrate {
		runStartupMigrations(pool)
	}

	// ---- Etat du schema, montre par GET /health (#80) ----
	schemaChecker, err := dbmigrate.NewChecker(pool, migrations.Files)
	if err != nil {
		log.Printf("[migrations] etat du schema indisponible : %v", err)
	}

	// ---- Redis Cache ----
	redisOpts, err := cfg.RedisOptions()
	if err != nil {
		log.Printf("[cache] %v, Redis desactive", err)
	}
	redisCache := cache.NewRedisCache(redisOpts, cfg.CacheTTL)
	defer redisCache.Close()

	// ---- Limiteurs (partages via Redis entre instances, sinon en memoire) ----
	ipLimiter, postLimiter := newLimiters(redisCache.Client())
	waitlistLimiter := newWaitlistLimiter(redisCache.Client())

	// ---- Changements par zone (remplace le WebSocket, compatible Vercel) ----
	zones := zonewatch.New(redisCache.Client())

	// ---- Repositories ----
	userRepo := repository.NewUserRepo(pool)
	messageRepo := repository.NewMessageRepo(pool)
	interactionRepo := repository.NewInteractionRepo(pool)
	gamRepo := repository.NewGamificationRepo(pool)
	blockRepo := repository.NewBlockRepo(pool)
	waitlistRepo := repository.NewWaitlistRepo(pool)

	// ---- Services ----
	authSvc := service.NewAuthService(userRepo, cfg.JWTSecret, cfg.JWTExpiry)
	authSvc.OnAccountDeleted(redisCache.InvalidateZone)
	if cfg.FirebaseProjectID != "" {
		authSvc.EnableFirebase(firebaseauth.NewVerifier(cfg.FirebaseProjectID), userRepo)
		log.Printf("connexion Firebase active (projet %s)", cfg.FirebaseProjectID)
	} else {
		log.Printf("FIREBASE_PROJECT_ID absent : POST /auth/firebase repond 503")
	}
	messageSvc := service.NewMessageService(messageRepo, gamRepo, interactionRepo, redisCache, zones).WithBlocks(blockRepo)
	messageSvc.EnableSponsored(repository.NewSponsoredRepo(pool))
	interactionSvc := service.NewInteractionService(interactionRepo, zones).WithBlocks(blockRepo)
	gamSvc := service.NewGamificationService(gamRepo)
	searchSvc := service.NewSearchService(messageRepo, userRepo)
	blockSvc := service.NewBlockService(blockRepo, redisCache)

	// ---- Handlers ----
	authH := handler.NewAuthHandler(authSvc)
	messageH := handler.NewMessageHandler(messageSvc)
	interactionH := handler.NewInteractionHandler(interactionSvc)
	gamH := handler.NewGamificationHandler(gamSvc)
	searchH := handler.NewSearchHandler(searchSvc)
	blockH := handler.NewBlockHandler(blockSvc)
	waitlistH := handler.NewWaitlistHandler(waitlistRepo)
	unsubscribeH := handler.NewWaitlistUnsubscribeHandler(waitlistRepo)
	rulesH := handler.NewRulesHandler(userRepo)
	adminStatsH := handler.NewAdminStatsHandler(repository.NewStatsRepo(pool), cfg.AdminStatsToken, config.MinAdminStatsTokenLen)
	switch {
	case adminStatsH.Enabled():
		log.Printf("statistiques internes actives (/api/v1/admin/stats)")
	case cfg.AdminStatsToken != "":
		log.Printf("ADMIN_STATS_TOKEN trop court (min %d caracteres) : statistiques internes desactivees", config.MinAdminStatsTokenLen)
	}
	// Outil de modération (#89) : même jeton que les statistiques.
	adminReportsH := handler.NewAdminReportsHandler(
		service.NewAdminModerationService(repository.NewModerationRepo(pool), redisCache, zones),
		cfg.AdminStatsToken, config.MinAdminStatsTokenLen)
	// « Règles de GeoNote » acceptées avant de publier (#88). Avant AntiSpam :
	// un refus n'use pas le délai entre deux notes.
	requireRules := handler.RequireRules(userRepo)

	// ---- Router ----
	r := chi.NewRouter()

	// Middlewares globaux
	r.Use(chimw.Logger)
	r.Use(chimw.Recoverer)
	r.Use(chimw.Timeout(30 * time.Second))
	r.Use(middleware.TrustedRealIP(cfg.TrustedIPHeader))
	r.Use(middleware.CORS(cfg.CORSAllowedOrigins))
	r.Use(middleware.RequestID)
	r.Use(middleware.SecurityHeaders)
	r.Use(middleware.RateLimit(ipLimiter)) // 10 req/s, burst 20, par IP

	// ---- Page d'accueil publique (FR/NL/EN), meme adresse que l'API ----
	if cfg.SiteEnabled {
		site.Register(func(pattern string, h http.HandlerFunc) {
			r.Get(pattern, h)
			r.Head(pattern, h) // moniteurs de disponibilite, apercus de liens
		})
		log.Printf("page d'accueil active sur /")
	} else {
		log.Printf("SITE_ENABLED absent : page d'accueil desactivee")
	}

	// ---- Routes ----
	r.Route("/api/v1", func(r chi.Router) {
		// Health
		r.Get("/health", handler.HealthCheck(pool, schemaChecker))
		// Statistiques internes (#34) : jeton ADMIN_STATS_TOKEN, sinon 404.
		// Toutes les methodes : le handler repond 404 a tout sauf un GET
		// autorise (pas de 405 qui revelerait la route).
		r.HandleFunc("/admin/stats", adminStatsH.Get)
		// Signalements à traiter et décisions (#89) : même jeton, même 404.
		r.HandleFunc("/admin/reports", adminReportsH.List)
		r.HandleFunc("/admin/reports/{id}", adminReportsH.Moderate)

		// Auth (public)
		r.Post("/auth/register", authH.Register)
		r.Post("/auth/login", authH.Login)
		r.Post("/auth/firebase", authH.FirebaseLogin) // Google via Firebase Authentication

		// Liste d'attente du site public (anti-spam par IP)
		r.With(middleware.PerIP(waitlistLimiter)).Post("/waitlist", waitlistH.Join)
		// Lien de désinscription en un clic de l'e-mail de lancement (#109),
		// même sans SITE_ENABLED. POST : bouton des messageries (RFC 8058).
		r.Get("/waitlist/unsubscribe", unsubscribeH.Unsubscribe)
		r.Post("/waitlist/unsubscribe", unsubscribeH.Unsubscribe)

		// Public routes with optional auth
		r.Group(func(r chi.Router) {
			r.Use(middleware.OptionalAuth(authSvc))

			r.Get("/messages/nearby", messageH.GetNearby)
			r.Get("/heatmap", messageH.GetHeatmap)
			r.Get("/leaderboard", messageH.GetLeaderboard)
			r.Get("/events", messageH.DetectEvents)
			r.Get("/zone/version", messageH.GetZoneVersion)
			// The author sees all their messages, others only the public ones.
			r.Get("/users/{id}/messages", messageH.GetByUser)
			// One note, same rule as its comments; used by shared links (#66).
			r.Get("/messages/{id}", messageH.GetByID)
			// The author reads the comments of all their messages, others only
			// those of public messages (#53). Signed in: comments of blocked
			// people are left out (#5).
			r.Get("/messages/{id}/comments", interactionH.GetComments)
		})

		// Search (public)
		r.Get("/search", searchH.Search)
		r.Get("/search/hashtags/popular", searchH.PopularHashtags)
		r.Get("/users/{id}/profile", gamH.GetUserProfile)

		// Authenticated routes
		r.Group(func(r chi.Router) {
			r.Use(middleware.Auth(authSvc))

			r.Get("/auth/me", authH.Me)
			r.Get("/me/profile", gamH.GetMyProfile)
			r.Delete("/me", authH.DeleteAccount)
			r.Get("/me/blocks", blockH.List)
			r.Post("/me/rules", rulesH.Accept)
			r.Post("/users/{id}/block", blockH.Block)
			r.Delete("/users/{id}/block", blockH.Unblock)

			r.With(requireRules, middleware.AntiSpam(postLimiter)).Post("/messages", messageH.Create)
			r.Delete("/messages/{id}", messageH.Delete)
			r.Post("/messages/{id}/unlock", messageH.UnlockMystery)

			r.Post("/messages/{id}/like", interactionH.ToggleLike)
			r.Post("/messages/{id}/react", interactionH.ToggleReaction)
			r.With(requireRules).Post("/messages/{id}/comments", interactionH.AddComment)
			r.Post("/messages/{id}/report", interactionH.ReportMessage)
			r.Delete("/comments/{commentId}", interactionH.DeleteComment)
		})
	})

	// ---- Server ----
	// PORT est fourni par Vercel (preset Go) ; 8080 en local et dans Docker.
	srv := &http.Server{
		Addr:              ":" + cfg.Port,
		Handler:           r,
		ReadHeaderTimeout: 5 * time.Second,
		ReadTimeout:       10 * time.Second,
		WriteTimeout:      15 * time.Second,
		IdleTimeout:       120 * time.Second,
	}

	go func() {
		log.Printf("GeoNote API sur http://localhost:%s", cfg.Port)
		if err := srv.ListenAndServe(); err != http.ErrServerClosed {
			log.Fatalf("erreur serveur: %v", err)
		}
	}()

	// ---- Effacement des messages expires depuis 30 jours (secours de
	// purge-expired-prod, #4) : en fond, au plus une fois par 24 h ----
	jobsCtx, stopJobs := context.WithCancel(context.Background())
	defer stopJobs()
	var jobsDone <-chan struct{}
	if cfg.AutoPurge {
		jobsDone = service.NewRetentionJob(pool, poolCfg, log.Printf).Start(jobsCtx)
	}

	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit
	log.Println("arret en cours...")
	stopJobs()
	if jobsDone != nil {
		// Laisser un passage en cours noter sa fin avant pool.Close().
		select {
		case <-jobsDone:
		case <-time.After(12 * time.Second):
		}
	}

	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if err := srv.Shutdown(ctx); err != nil {
		log.Fatalf("arret force: %v", err)
	}
	log.Println("serveur arrete")
}

// runStartupMigrations applique les migrations additives qui manquent
// (internal/dbmigrate). Un refus ou un echec est journalise, sans URL ni
// donnee, et l'API demarre quand meme.
func runStartupMigrations(pool *pgxpool.Pool) {
	ctx, cancel := context.WithTimeout(context.Background(), 60*time.Second)
	defer cancel()
	res, err := dbmigrate.Run(ctx, pool, migrations.Files, log.Printf)
	switch {
	case err != nil:
		log.Printf("[migrations] rien de plus n'est applique : %v", err)
	case len(res.Applied) > 0:
		log.Printf("[migrations] %d migration(s) appliquee(s)", len(res.Applied))
	}
}
