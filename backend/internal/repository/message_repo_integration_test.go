package repository

import (
	"context"
	"errors"
	"math"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
)

// TestMessageRepoDeleteReturnsLocation runs against a real PostgreSQL + PostGIS
// database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
func TestMessageRepoDeleteReturnsLocation(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()

	var userID, otherID, msgID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('zone-owner@example.test', 'zone_owner', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('zone-other@example.test', 'zone_other', 'x') RETURNING id`).Scan(&otherID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, otherID)
	if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility)
		VALUES ($1, 'test', ST_SetSRID(ST_MakePoint(4.3525, 50.8467), 4326), 'public') RETURNING id`,
		userID).Scan(&msgID); err != nil {
		t.Fatal(err)
	}

	repo := NewMessageRepo(pool)
	if _, err := repo.Delete(ctx, msgID, otherID); !errors.Is(err, ErrNotFound) {
		t.Fatalf("un autre utilisateur a pu supprimer le message: %v", err)
	}
	d, err := repo.Delete(ctx, msgID, userID)
	if err != nil {
		t.Fatal(err)
	}
	if math.Abs(d.Latitude-50.8467) > 1e-9 || math.Abs(d.Longitude-4.3525) > 1e-9 {
		t.Fatalf("position renvoyee inattendue: %+v", d)
	}
	if d.Visibility != "public" || d.ScheduledAt != nil {
		t.Fatalf("champs renvoyes inattendus: %+v", d)
	}
	if _, err := repo.Delete(ctx, msgID, userID); !errors.Is(err, ErrNotFound) {
		t.Fatalf("double suppression: %v", err)
	}
}

func TestInteractionRepoHideMessageReturnsPlaceOnce(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()

	var userID, msgID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('zone-hide@example.test', 'zone_hide', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)
	if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility)
		VALUES ($1, 'test', ST_SetSRID(ST_MakePoint(5.5797, 50.6326), 4326), 'public') RETURNING id`,
		userID).Scan(&msgID); err != nil {
		t.Fatal(err)
	}

	repo := NewInteractionRepo(pool)
	p, err := repo.HideMessage(ctx, msgID)
	if err != nil || p == nil {
		t.Fatalf("premier masquage: %+v, %v", p, err)
	}
	if math.Abs(p.Latitude-50.6326) > 1e-9 || math.Abs(p.Longitude-5.5797) > 1e-9 || p.Visibility != "public" {
		t.Fatalf("position renvoyee inattendue: %+v", p)
	}
	// Deja masque : rien a signaler.
	if p, err := repo.HideMessage(ctx, msgID); err != nil || p != nil {
		t.Fatalf("deuxieme masquage: %+v, %v", p, err)
	}
}

// TestMessageRepoGetByUserPublicOnly: other people must only see what the map
// shows to everyone (skipped unless GEONOTE_POSTGIS_TEST_URL is set).
func TestMessageRepoGetByUserPublicOnly(t *testing.T) {
	url := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if url == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	pool, err := pgxpool.New(ctx, url)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()

	var userID string
	if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash)
		VALUES ('profile-owner@example.test', 'profile_owner', 'x') RETURNING id`).Scan(&userID); err != nil {
		t.Fatal(err)
	}
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, userID)

	insert := func(content, visibility, extra string) {
		t.Helper()
		if _, err := pool.Exec(ctx, `INSERT INTO messages (user_id, content, location, visibility)
			VALUES ($1, $2, ST_SetSRID(ST_MakePoint(4.3525, 50.8467), 4326), $3)`,
			userID, content, visibility); err != nil {
			t.Fatal(err)
		}
		if extra != "" {
			if _, err := pool.Exec(ctx, `UPDATE messages SET `+extra+` WHERE user_id = $1 AND content = $2`,
				userID, content); err != nil {
				t.Fatal(err)
			}
		}
	}
	insert("visible", "public", "")
	insert("prive", "private", "")
	insert("amis", "friends", "")
	insert("masque", "public", "is_hidden = true")
	insert("expire", "public", "expires_at = NOW() - interval '1 hour'")
	insert("capsule", "public", "scheduled_at = NOW() + interval '1 day'")

	repo := NewMessageRepo(pool)
	others, err := repo.GetByUser(ctx, userID, "", true)
	if err != nil {
		t.Fatal(err)
	}
	if len(others) != 1 || others[0].Content != "visible" {
		t.Fatalf("vu par les autres: %+v, attendu seulement « visible »", others)
	}
	own, err := repo.GetByUser(ctx, userID, userID, false)
	if err != nil {
		t.Fatal(err)
	}
	if len(own) != 6 {
		t.Fatalf("l'auteur voit %d messages, attendu 6", len(own))
	}
}
