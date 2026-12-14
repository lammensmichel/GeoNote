package handler

import (
	"context"
	"net/http"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
)

// SchemaChecker donne l'etat des migrations (dbmigrate.Checker) :
// "a_jour", "en_attente" ou "inconnu".
type SchemaChecker interface {
	Status(ctx context.Context) string
}

// HealthCheck repond 503 si la base est injoignable. Sinon « ok », avec
// l'etat du schema (ticket #80) : il permet de verifier depuis l'exterieur
// que l'API a bien applique ses migrations, sans lire les journaux. Un
// schema « inconnu » ou « en_attente » ne change pas la sante.
func HealthCheck(pool *pgxpool.Pool, schema SchemaChecker) http.HandlerFunc {
	return healthCheck(pool.Ping, schema)
}

func healthCheck(ping func(context.Context) error, schema SchemaChecker) http.HandlerFunc {
	return func(w http.ResponseWriter, r *http.Request) {
		ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
		defer cancel()

		if err := ping(ctx); err != nil {
			WriteError(w, http.StatusServiceUnavailable, "DB_DOWN", "Base de donnees inaccessible")
			return
		}

		status := "inconnu"
		if schema != nil {
			status = schema.Status(ctx) // meme limite de 2 s que le ping
		}
		WriteJSON(w, http.StatusOK, map[string]string{
			"status": "ok",
			"db":     "connected",
			"schema": status,
		})
	}
}
