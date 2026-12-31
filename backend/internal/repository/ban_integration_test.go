package repository

import (
	"context"
	"errors"
	"os"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// TestBanAuthor (#89) needs a PostGIS database with every migration applied
// (GEONOTE_POSTGIS_TEST_URL). Never point it at production. Its rows are
// removed at the end (users ON DELETE CASCADE).
func TestBanAuthor(t *testing.T) {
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

	const (
		author   = "d0000000-0000-0000-0000-0000000b8901"
		other    = "d0000000-0000-0000-0000-0000000b8902"
		official = "d0000000-0000-0000-0000-0000000b8903"
		n1       = "e0000000-0000-0000-0000-0000000b8901" // reported, public
		n2       = "e0000000-0000-0000-0000-0000000b8902" // public, elsewhere
		n3       = "e0000000-0000-0000-0000-0000000b8903" // already hidden
		n4       = "e0000000-0000-0000-0000-0000000b8904" // someone else's
		n5       = "e0000000-0000-0000-0000-0000000b8905" // official account's
	)
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = ANY($1::uuid[])`, []string{author, other, official}) //nolint:errcheck
	mustExec := func(sql string, args ...any) {
		t.Helper()
		if _, err := pool.Exec(ctx, sql, args...); err != nil {
			t.Fatal(err)
		}
	}
	mustExec(`INSERT INTO users (id, username, email, rules_version) VALUES
		($1, 'ban_author', 'ban_author@example.invalid', $4), ($2, 'ban_other', 'ban_other@example.invalid', $4),
		($3, 'ban_official', 'ban_official@example.invalid', $4)`, author, other, official, model.RulesVersion)
	mustExec(`UPDATE users SET role = 'official' WHERE id = $1`, official)
	const bxl = `ST_SetSRID(ST_MakePoint(4.35, 50.85), 4326)`
	const antw = `ST_SetSRID(ST_MakePoint(4.40, 51.22), 4326)`
	mustExec(`INSERT INTO messages (id, user_id, content, location, is_hidden) VALUES
		($1, $6, 'ban 1', `+bxl+`, false), ($2, $6, 'ban 2', `+antw+`, false), ($3, $6, 'ban 3', `+bxl+`, true),
		($4, $7, 'ban 4', `+bxl+`, false), ($5, $8, 'ban 5', `+bxl+`, false)`,
		n1, n2, n3, n4, n5, author, other, official)
	mustExec(`INSERT INTO content_reports (reporter_id, message_id, reason) VALUES ($1, $2, 'harassment'), ($1, $3, 'spam'), ($4, $5, 'spam')`,
		other, n1, n2, author, n4)

	users := NewUserRepo(pool)
	if ok, banned, err := users.PublishState(ctx, author); err != nil || !ok || banned {
		t.Fatalf("before ban: accepted=%v banned=%v err=%v", ok, banned, err)
	}

	mod := NewModerationRepo(pool)
	places, err := mod.BanAuthor(ctx, n1)
	if err != nil {
		t.Fatal(err)
	}
	if len(places) != 2 { // n1 and n2; n3 was already hidden
		t.Fatalf("places %d, want 2: %+v", len(places), places)
	}

	var hidden int
	if err := pool.QueryRow(ctx, `SELECT COUNT(*) FROM messages WHERE user_id = $1 AND is_hidden`, author).Scan(&hidden); err != nil || hidden != 3 {
		t.Fatalf("hidden notes of the author: %d (%v), want 3", hidden, err)
	}
	var otherHidden bool
	if err := pool.QueryRow(ctx, `SELECT is_hidden FROM messages WHERE id = $1`, n4).Scan(&otherHidden); err != nil || otherHidden {
		t.Fatalf("someone else's note hidden: %v (%v)", otherHidden, err)
	}
	var open int
	if err := pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM content_reports WHERE message_id = ANY($1::uuid[]) AND resolved_at IS NULL`,
		[]string{n1, n2}).Scan(&open); err != nil || open != 0 {
		t.Fatalf("open reports on the author's notes: %d (%v)", open, err)
	}
	if err := pool.QueryRow(ctx,
		`SELECT COUNT(*) FROM content_reports WHERE message_id = $1 AND resolved_at IS NULL`, n4).Scan(&open); err != nil || open != 1 {
		t.Fatalf("report made by the banned author on another note was handled: %d (%v)", open, err)
	}

	if ok, banned, err := users.PublishState(ctx, author); err != nil || !ok || !banned {
		t.Fatalf("after ban: accepted=%v banned=%v err=%v", ok, banned, err)
	}
	u, err := users.GetByEmail(ctx, "ban_author@example.invalid")
	if err != nil || !u.Banned {
		t.Fatalf("GetByEmail: %+v %v", u, err)
	}
	if u, err := users.GetByID(ctx, other); err != nil || u.Banned {
		t.Fatalf("other user banned: %+v %v", u, err)
	}

	// keep is refused while the author is banned; the note stays hidden
	if _, err := mod.Moderate(ctx, n1, model.ModerationKeep); !errors.Is(err, ErrAuthorBanned) {
		t.Fatalf("keep of a banned author's note: %v, want ErrAuthorBanned", err)
	}
	// banning again keeps the first date and has nothing more to hide
	var first, again string
	if err := pool.QueryRow(ctx, `SELECT banned_at::text FROM users WHERE id = $1`, author).Scan(&first); err != nil {
		t.Fatal(err)
	}
	if places, err := mod.BanAuthor(ctx, n2); err != nil || len(places) != 0 {
		t.Fatalf("second ban: %+v %v", places, err)
	}
	if err := pool.QueryRow(ctx, `SELECT banned_at::text FROM users WHERE id = $1`, author).Scan(&again); err != nil || again != first {
		t.Fatalf("banned_at changed: %s → %s (%v)", first, again, err)
	}

	if _, err := mod.BanAuthor(ctx, n5); !errors.Is(err, ErrOfficialAccount) {
		t.Fatalf("official account: %v, want ErrOfficialAccount", err)
	}
	if _, err := mod.BanAuthor(ctx, "f0000000-0000-0000-0000-000000000000"); !errors.Is(err, ErrNotFound) {
		t.Fatalf("unknown note: %v, want ErrNotFound", err)
	}
	if ok, banned, err := users.PublishState(ctx, "f0000000-0000-0000-0000-000000000000"); err != nil || ok || banned {
		t.Fatalf("unknown user: %v %v %v", ok, banned, err)
	}
}

// TestBanRaces (#89): a note, a comment or a « keep » that runs while a ban is
// being written waits for it and then sees it, instead of slipping through.
func TestBanRaces(t *testing.T) {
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

	const (
		author = "d0000000-0000-0000-0000-0000000b8911"
		note   = "e0000000-0000-0000-0000-0000000b8911"
	)
	defer pool.Exec(ctx, `DELETE FROM users WHERE id = $1`, author) //nolint:errcheck
	if _, err := pool.Exec(ctx, `INSERT INTO users (id, username, email) VALUES ($1, 'race_author', 'race_author@example.invalid')`, author); err != nil {
		t.Fatal(err)
	}
	if _, err := pool.Exec(ctx, `INSERT INTO messages (id, user_id, content, location, is_hidden)
		VALUES ($1, $2, 'race', ST_SetSRID(ST_MakePoint(4.35, 50.85), 4326), true)`, note, author); err != nil {
		t.Fatal(err)
	}

	// A ban in progress: the author's row locked and banned, not committed yet.
	ban, err := pool.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer ban.Rollback(ctx) //nolint:errcheck
	if _, err := ban.Exec(ctx, `SELECT 1 FROM users WHERE id = $1 FOR UPDATE`, author); err != nil {
		t.Fatal(err)
	}
	if _, err := ban.Exec(ctx, `UPDATE users SET banned_at = NOW() WHERE id = $1`, author); err != nil {
		t.Fatal(err)
	}

	type result struct {
		name string
		err  error
	}
	done := make(chan result, 3)
	go func() {
		_, err := NewMessageRepo(pool).Create(ctx, author, model.CreateMessageRequest{Content: "pendant le ban", Latitude: 50.85, Longitude: 4.35})
		done <- result{"note", err}
	}()
	go func() {
		_, err := NewInteractionRepo(pool).AddComment(ctx, note, author, "pendant le ban")
		done <- result{"comment", err}
	}()
	go func() {
		_, err := NewModerationRepo(pool).Moderate(ctx, note, model.ModerationKeep)
		done <- result{"keep", err}
	}()
	time.Sleep(300 * time.Millisecond) // let the three wait for the lock
	if err := ban.Commit(ctx); err != nil {
		t.Fatal(err)
	}
	for i := 0; i < 3; i++ {
		r := <-done
		want := ErrBanned
		if r.name == "keep" {
			want = ErrAuthorBanned
		}
		if !errors.Is(r.err, want) {
			t.Errorf("%s during the ban: %v, want %v", r.name, r.err, want)
		}
	}
	var visible, comments int
	if err := pool.QueryRow(ctx, `SELECT COUNT(*) FROM messages WHERE user_id = $1 AND NOT is_hidden`, author).Scan(&visible); err != nil || visible != 0 {
		t.Fatalf("visible notes of the banned author: %d (%v)", visible, err)
	}
	if err := pool.QueryRow(ctx, `SELECT COUNT(*) FROM interactions WHERE user_id = $1`, author).Scan(&comments); err != nil || comments != 0 {
		t.Fatalf("comments of the banned author: %d (%v)", comments, err)
	}
}
