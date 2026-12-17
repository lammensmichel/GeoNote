package repository

import (
	"context"
	"os"
	"testing"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestMessagesExposeTeaserAndOfficialAuthor checks ticket #10 against a real
// PostgreSQL + PostGIS database with every migration applied (skipped unless
// GEONOTE_POSTGIS_TEST_URL is set). Never point it at production.
//
// The API sends the teaser of mystery messages only, and author_official for
// messages of the official account, on the map, on profiles and in search.
// The messages sit at (0.7, 0.7), in the sea, so no other data interferes.
func TestMessagesExposeTeaserAndOfficialAuthor(t *testing.T) {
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

	newUser := func(name, role string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO users (email, username, password_hash, role)
			VALUES ($1 || '@example.test', $1, 'x', $2) RETURNING id`, name, role).Scan(&id); err != nil {
			t.Fatal(err)
		}
		t.Cleanup(func() { pool.Exec(context.Background(), `DELETE FROM users WHERE id = $1`, id) })
		return id
	}
	official := newUser("teaser_official", "official")
	person := newUser("teaser_person", "user")

	insert := func(userID, msgType, teaser string) string {
		t.Helper()
		var id string
		if err := pool.QueryRow(ctx, `INSERT INTO messages (user_id, content, location, visibility, hashtags, message_type, teaser)
			VALUES ($1, 'texte #seedteaser', ST_SetSRID(ST_MakePoint(0.7, 0.7), 4326), 'public', ARRAY['seedteaser'], $2, NULLIF($3, ''))
			RETURNING id`, userID, msgType, teaser).Scan(&id); err != nil {
			t.Fatal(err)
		}
		return id
	}
	mystery := insert(official, "mystery", "Sous le pont, un secret")
	standardWithTeaser := insert(official, "standard", "ne doit pas sortir")
	personal := insert(person, "standard", "")

	type want struct {
		teaser   string
		official bool
	}
	expected := map[string]want{
		mystery:            {"Sous le pont, un secret", true},
		standardWithTeaser: {"", true},
		personal:           {"", false},
	}
	check := func(where string, msgs []model.Message) {
		t.Helper()
		seen := 0
		for _, m := range msgs {
			w, ok := expected[m.ID]
			if !ok {
				continue
			}
			seen++
			if m.Teaser != w.teaser || m.AuthorOfficial != w.official {
				t.Errorf("%s, %s: teaser=%q official=%v, attendu teaser=%q official=%v",
					where, m.MessageType, m.Teaser, m.AuthorOfficial, w.teaser, w.official)
			}
		}
		if seen == 0 {
			t.Errorf("%s: aucun message de test renvoye", where)
		}
	}

	repo := NewMessageRepo(pool)

	nearby, err := repo.GetNearby(ctx, model.NearbyQuery{Latitude: 0.7, Longitude: 0.7, Radius: 100, Limit: 50})
	if err != nil {
		t.Fatal(err)
	}
	check("carte", nearby)
	if len(nearby) < 3 {
		t.Errorf("carte: %d messages, attendu 3 (les jointures ne doivent pas en perdre)", len(nearby))
	}

	byOfficial, err := repo.GetByUser(ctx, official, "", true)
	if err != nil {
		t.Fatal(err)
	}
	check("profil officiel", byOfficial)
	byPerson, err := repo.GetByUser(ctx, person, "", true)
	if err != nil {
		t.Fatal(err)
	}
	check("profil personne", byPerson)

	found, _, err := repo.SearchByHashtag(ctx, "seedteaser", 50, 0)
	if err != nil {
		t.Fatal(err)
	}
	check("recherche", found) // mysteries are never in search; the others are

	created, err := repo.Create(ctx, official, model.CreateMessageRequest{
		Content: "nouveau", Latitude: 0.7, Longitude: 0.7, MessageType: "standard",
	})
	if err != nil {
		t.Fatal(err)
	}
	if !created.AuthorOfficial {
		t.Error("creation par le compte officiel: author_official=false")
	}
}
