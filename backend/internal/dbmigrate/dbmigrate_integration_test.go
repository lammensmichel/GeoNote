package dbmigrate

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"errors"
	"fmt"
	"io/fs"
	"net/url"
	"os"
	"strings"
	"sync"
	"testing"
	"testing/fstest"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/migrations"
)

// Tests sur une vraie base PostGIS (CI « Migrations », ou en local avec
// GEONOTE_POSTGIS_TEST_URL). Chaque test cree sa propre base vide, puis la
// supprime : la base de la CI n'est pas touchee. Jamais la production.

// tempDB cree une base vide et renvoie son URL.
func tempDB(t *testing.T) string {
	t.Helper()
	base := os.Getenv("GEONOTE_POSTGIS_TEST_URL")
	if base == "" {
		t.Skip("GEONOTE_POSTGIS_TEST_URL not set")
	}
	ctx := context.Background()
	admin, err := pgx.Connect(ctx, base)
	if err != nil {
		t.Fatal(err)
	}
	defer admin.Close(ctx)

	b := make([]byte, 6)
	_, _ = rand.Read(b)
	name := "geonote_mig_" + hex.EncodeToString(b)
	if _, err := admin.Exec(ctx, "CREATE DATABASE "+name); err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() {
		c, err := pgx.Connect(context.Background(), base)
		if err != nil {
			return
		}
		defer c.Close(context.Background())
		_, _ = c.Exec(context.Background(), "DROP DATABASE IF EXISTS "+name+" WITH (FORCE)")
	})

	u, err := url.Parse(base)
	if err != nil {
		t.Fatal(err)
	}
	u.Path = "/" + name
	return u.String()
}

func openPool(t *testing.T, dbURL string) *pgxpool.Pool {
	t.Helper()
	pool, err := pgxpool.New(context.Background(), dbURL)
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(pool.Close)
	return pool
}

// logs garde les lignes journalisees (pour verifier qu'aucune ne cite
// l'URL ni une donnee).
type logs struct {
	mu    sync.Mutex
	lines []string
}

func (l *logs) printf(format string, args ...any) {
	l.mu.Lock()
	defer l.mu.Unlock()
	l.lines = append(l.lines, fmt.Sprintf(format, args...))
}

func (l *logs) all() string {
	l.mu.Lock()
	defer l.mu.Unlock()
	return strings.Join(l.lines, "\n")
}

// subset : les migrations embarquees, sans celles de skip, plus extra.
func subset(t *testing.T, skip []string, extra map[string]string) fs.FS {
	t.Helper()
	out := fstest.MapFS{}
	names, err := fs.Glob(migrations.Files, "*.up.sql")
	if err != nil {
		t.Fatal(err)
	}
	for _, n := range names {
		keep := true
		for _, s := range skip {
			if strings.HasPrefix(n, s+"_") {
				keep = false
			}
		}
		if keep {
			b, _ := fs.ReadFile(migrations.Files, n)
			out[n] = &fstest.MapFile{Data: b}
		}
	}
	for n, sql := range extra {
		out[n] = &fstest.MapFile{Data: []byte(sql)}
	}
	return out
}

func versions(t *testing.T, pool *pgxpool.Pool) []string {
	t.Helper()
	rows, err := pool.Query(context.Background(), `SELECT version FROM schema_migrations ORDER BY version`)
	if err != nil {
		t.Fatal(err)
	}
	v, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		t.Fatal(err)
	}
	return v
}

func allVersions(t *testing.T) []string {
	t.Helper()
	files, err := load(migrations.Files)
	if err != nil {
		t.Fatal(err)
	}
	var v []string
	for _, f := range files {
		v = append(v, f.version)
	}
	return v
}

func checkNoSecret(t *testing.T, l *logs, dbURL string) {
	t.Helper()
	u, _ := url.Parse(dbURL)
	text := l.all()
	for _, s := range []string{dbURL, u.Host, u.Hostname(), u.User.Username()} {
		if s != "" && strings.Contains(text, s) {
			t.Errorf("le journal cite %q :\n%s", s, text)
		}
	}
}

// applyManually applique les migrations embarquees jusqu'a upto (sauf
// skip), sans controle, et les enregistre : comme Michel avec
// scripts/migrate.sh a la main.
func applyManually(t *testing.T, pool *pgxpool.Pool, upto string, skip ...string) {
	t.Helper()
	ctx := context.Background()
	if _, err := pool.Exec(ctx, `CREATE TABLE IF NOT EXISTS schema_migrations (
		version TEXT PRIMARY KEY, applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW())`); err != nil {
		t.Fatal(err)
	}
	files, err := load(migrations.Files)
	if err != nil {
		t.Fatal(err)
	}
next:
	for _, f := range files {
		if f.version[:3] > upto {
			continue
		}
		for _, s := range skip {
			if f.version[:3] == s {
				continue next
			}
		}
		if _, err := pool.Exec(ctx, string(f.sql)); err != nil {
			t.Fatalf("%s : %v", f.version, err)
		}
		if _, err := pool.Exec(ctx, `INSERT INTO schema_migrations (version) VALUES ($1)`, f.version); err != nil {
			t.Fatal(err)
		}
	}
}

func versionsFrom(t *testing.T, from string) []string {
	t.Helper()
	var out []string
	for _, v := range allVersions(t) {
		if v[:3] >= from {
			out = append(out, v)
		}
	}
	return out
}

// Base vide : 001 et 003 ne sont pas additives (UPDATE dans un
// declencheur), donc rien n'est fait, comme avec migrate-prod. Une base
// neuve se cree a la main (docs/migrations.md).
func TestRunEmptyDatabase(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	ctx := context.Background()
	l := &logs{}

	res, err := Run(ctx, pool, migrations.Files, l.printf)
	if !errors.Is(err, ErrNotAdditive) {
		t.Fatalf("err = %v, attendu ErrNotAdditive", err)
	}
	if len(res.Applied) != 0 || len(res.Refused["001_init_schema"]) == 0 || len(res.Refused["003_viral_features"]) == 0 {
		t.Fatalf("res = %+v", res)
	}
	var hasTable bool
	if err := pool.QueryRow(ctx, `SELECT to_regclass('public.schema_migrations') IS NOT NULL
		OR to_regclass('public.users') IS NOT NULL`).Scan(&hasTable); err != nil || hasTable {
		t.Fatalf("la base a change (%v)", err)
	}
	checkNoSecret(t, l, dbURL)
}

// Base a jour : une lecture, rien a faire, pas d'erreur.
func TestRunUpToDate(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	applyManually(t, pool, "999")
	l := &logs{}

	res, err := Run(context.Background(), pool, migrations.Files, l.printf)
	if err != nil || len(res.Applied) != 0 {
		t.Fatalf("res = %+v, err = %v", res, err)
	}
	if l.all() != "" {
		t.Fatalf("journal inattendu :\n%s", l.all())
	}
	var seed int
	if err := pool.QueryRow(context.Background(), `SELECT count(*) FROM schema_migrations WHERE version LIKE '%seed%'`).Scan(&seed); err != nil || seed != 0 {
		t.Fatalf("donnees de test : %d (%v)", seed, err)
	}
}

// Etat possible de la production : 012 a 014 faites mais pas 011, ni 015.
func TestRunFillsGap(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	ctx := context.Background()
	applyManually(t, pool, "014", "011")
	l := &logs{}

	res, err := Run(ctx, pool, migrations.Files, l.printf)
	if err != nil {
		t.Fatal(err)
	}
	// 011, puis 015 et les suivantes (016 : contenu de depart, #79).
	want := append([]string{"011_user_blocks"}, versionsFrom(t, "015")...)
	if strings.Join(res.Applied, ",") != strings.Join(want, ",") {
		t.Fatalf("appliquees = %v, attendu %v", res.Applied, want)
	}
	for _, table := range []string{"user_blocks", "sponsored_campaigns", "advertisers"} {
		var ok bool
		if err := pool.QueryRow(ctx, `SELECT to_regclass('public.'||$1) IS NOT NULL`, table).Scan(&ok); err != nil || !ok {
			t.Fatalf("table %s absente (%v)", table, err)
		}
	}
	if got := versions(t, pool); strings.Join(got, ",") != strings.Join(allVersions(t), ",") {
		t.Fatalf("schema_migrations = %v", got)
	}
	if !strings.Contains(l.all(), "011_user_blocks") {
		t.Fatalf("journal :\n%s", l.all())
	}
	checkNoSecret(t, l, dbURL)
}

func TestRunRefusesNonAdditive(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	ctx := context.Background()
	applyManually(t, pool, "014")
	before := versions(t, pool)
	l := &logs{}

	// 015 (additive) + 999 (destructive) a faire : rien n'est applique.
	fsys := subset(t, nil, map[string]string{
		"999_ci_bad.up.sql": "DELETE FROM users WHERE false;",
	})
	res, err := Run(ctx, pool, fsys, l.printf)
	if !errors.Is(err, ErrNotAdditive) {
		t.Fatalf("err = %v, attendu ErrNotAdditive", err)
	}
	if len(res.Applied) != 0 || len(res.Refused["999_ci_bad"]) == 0 || len(res.Refused) != 1 {
		t.Fatalf("res = %+v", res)
	}
	if got := versions(t, pool); strings.Join(got, ",") != strings.Join(before, ",") {
		t.Fatalf("schema_migrations a change : %v", got)
	}
	var ok bool
	if err := pool.QueryRow(ctx, `SELECT to_regclass('public.sponsored_campaigns') IS NULL`).Scan(&ok); err != nil || !ok {
		t.Fatalf("015 appliquee malgre le refus (%v)", err)
	}
	if !strings.Contains(l.all(), "999_ci_bad") || !strings.Contains(l.all(), "DELETE") {
		t.Fatalf("refus pas journalise :\n%s", l.all())
	}
	checkNoSecret(t, l, dbURL)
}

func TestRunNeedsBaseline(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	ctx := context.Background()

	// Base creee a la main (comme Docker) : des tables, aucune migration notee.
	if _, err := pool.Exec(ctx, `CREATE TABLE users (id INT)`); err != nil {
		t.Fatal(err)
	}
	_, err := Run(ctx, pool, subset(t, []string{"001", "003"}, nil), (&logs{}).printf)
	if !errors.Is(err, ErrNeedsBaseline) {
		t.Fatalf("err = %v, attendu ErrNeedsBaseline", err)
	}
	var hasTable bool
	if err := pool.QueryRow(ctx, `SELECT to_regclass('public.schema_migrations') IS NOT NULL`).Scan(&hasTable); err != nil || hasTable {
		t.Fatalf("schema_migrations creee quand meme (%v)", err)
	}
}

// Une migration qui echoue sur une donnee : rien n'est garde, et le journal
// ne montre que le code SQLSTATE, pas la valeur.
func TestRunFailureHidesData(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	ctx := context.Background()
	l := &logs{}

	fsys := fstest.MapFS{
		"001_ok.up.sql":  {Data: []byte("CREATE TABLE a (id INT);")},
		"002_bad.up.sql": {Data: []byte("CREATE TABLE b (id INT); SELECT 'valeur-secrete-42'::int;")},
		"003_ok.up.sql":  {Data: []byte("CREATE TABLE c (id INT);")},
	}
	res, err := Run(ctx, pool, fsys, l.printf)
	if err == nil {
		t.Fatal("erreur attendue")
	}
	if strings.Contains(err.Error(), "valeur-secrete") || !strings.Contains(err.Error(), "22P02") {
		t.Fatalf("erreur = %q", err)
	}
	if len(res.Applied) != 1 || res.Applied[0] != "001_ok" {
		t.Fatalf("appliquees = %v", res.Applied)
	}
	var b, c bool
	if err := pool.QueryRow(ctx, `SELECT to_regclass('public.b') IS NOT NULL, to_regclass('public.c') IS NOT NULL`).Scan(&b, &c); err != nil || b || c {
		t.Fatalf("b=%v c=%v (%v)", b, c, err)
	}
	if got := versions(t, pool); strings.Join(got, ",") != "001_ok" {
		t.Fatalf("schema_migrations = %v", got)
	}
}

// Plusieurs instances qui demarrent en meme temps : chaque migration est
// appliquee une seule fois, aucune instance n'echoue.
func TestRunConcurrentStarts(t *testing.T) {
	dbURL := tempDB(t)
	applyManually(t, openPool(t, dbURL), "010")
	ctx, cancel := context.WithTimeout(context.Background(), 2*time.Minute)
	defer cancel()

	const instances = 4
	var wg sync.WaitGroup
	results := make([]Result, instances)
	errs := make([]error, instances)
	start := make(chan struct{})
	for i := 0; i < instances; i++ {
		pool := openPool(t, dbURL) // un pool par instance, comme sur Vercel
		wg.Add(1)
		go func(i int) {
			defer wg.Done()
			<-start
			results[i], errs[i] = Run(ctx, pool, migrations.Files, (&logs{}).printf)
		}(i)
	}
	close(start)
	wg.Wait()

	seen := map[string]int{}
	for i := 0; i < instances; i++ {
		if errs[i] != nil {
			t.Fatalf("instance %d : %v", i, errs[i])
		}
		for _, v := range results[i].Applied {
			seen[v]++
		}
	}
	want := versionsFrom(t, "011")
	if len(seen) != len(want) {
		t.Fatalf("%d migrations appliquees, attendu %d (%v)", len(seen), len(want), seen)
	}
	for v, n := range seen {
		if n != 1 {
			t.Fatalf("%s appliquee %d fois", v, n)
		}
	}
	if got := versions(t, openPool(t, dbURL)); strings.Join(got, ",") != strings.Join(allVersions(t), ",") {
		t.Fatalf("schema_migrations = %v", got)
	}
}

// Une autre instance tient le verrou : pas d'attente, rien d'applique,
// pas d'erreur (elle s'en charge).
func TestRunDoesNotWaitForLock(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	applyManually(t, pool, "014")
	ctx := context.Background()

	holder, err := pgx.Connect(ctx, dbURL)
	if err != nil {
		t.Fatal(err)
	}
	defer holder.Close(ctx)
	tx, err := holder.Begin(ctx)
	if err != nil {
		t.Fatal(err)
	}
	defer tx.Rollback(ctx) //nolint:errcheck
	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock($1)`, lockKey); err != nil {
		t.Fatal(err)
	}

	started := time.Now()
	res, err := Run(ctx, pool, migrations.Files, (&logs{}).printf)
	if err != nil || !res.Busy || len(res.Applied) != 0 {
		t.Fatalf("res = %+v, err = %v", res, err)
	}
	if d := time.Since(started); d > 5*time.Second {
		t.Fatalf("a attendu %v", d)
	}
	_ = tx.Rollback(ctx)

	res, err = Run(ctx, pool, migrations.Files, (&logs{}).printf)
	if err != nil || strings.Join(res.Applied, ",") != strings.Join(versionsFrom(t, "015"), ",") {
		t.Fatalf("apres le verrou : %+v, %v", res, err)
	}
}

// Ce qu'une migration change dans sa session ne reste pas sur les
// connexions de l'API ; un BOM en tete de fichier passe (comme psql).
func TestRunSessionAndBOM(t *testing.T) {
	dbURL := tempDB(t)
	cfg, err := pgxpool.ParseConfig(dbURL)
	if err != nil {
		t.Fatal(err)
	}
	cfg.MaxConns = 1
	pool, err := pgxpool.NewWithConfig(context.Background(), cfg)
	if err != nil {
		t.Fatal(err)
	}
	defer pool.Close()
	ctx := context.Background()

	fsys := fstest.MapFS{
		"001_a.up.sql": {Data: []byte("\xEF\xBB\xBFCREATE TABLE a (id INT);")},
		"002_b.up.sql": {Data: []byte("CREATE TABLE b (id INT); SET work_mem = '7MB'; CREATE TEMP TABLE tmp_x (id INT);")},
	}
	res, err := Run(ctx, pool, fsys, (&logs{}).printf)
	if err != nil || len(res.Applied) != 2 {
		t.Fatalf("res = %+v, err = %v", res, err)
	}
	var workMem string
	var tmp bool
	if err := pool.QueryRow(ctx, `SELECT current_setting('work_mem'), to_regclass('pg_temp.tmp_x') IS NOT NULL`).Scan(&workMem, &tmp); err != nil {
		t.Fatal(err)
	}
	if workMem == "7MB" || tmp {
		t.Fatalf("session modifiee : work_mem=%s temp=%v", workMem, tmp)
	}
}

// Etat du schema pour GET /health (#80) : base sans schema_migrations, en
// retard, puis a jour.
func TestCheckerStatus(t *testing.T) {
	dbURL := tempDB(t)
	pool := openPool(t, dbURL)
	ctx := context.Background()
	c, err := NewChecker(pool, migrations.Files)
	if err != nil {
		t.Fatal(err)
	}

	// Horloge de test : « en_attente » est garde OtherTTL, on avance
	// d'autant entre deux etapes.
	clock := time.Now()
	c.now = func() time.Time { return clock }
	next := func() { clock = clock.Add(OtherTTL) }

	if got := c.Status(ctx); got != SchemaPending {
		t.Fatalf("base vide : %q, attendu %q", got, SchemaPending)
	}
	applyManually(t, pool, "014")
	// Dans le delai, l'etat garde est rendu sans relire la base.
	if got := c.Status(ctx); got != SchemaPending {
		t.Fatalf("dans le delai : %q, attendu %q", got, SchemaPending)
	}
	next()
	if got := c.Status(ctx); got != SchemaPending {
		t.Fatalf("jusqu'a 014 : %q, attendu %q", got, SchemaPending)
	}
	applyManually(t, pool, "999", versionsUpTo(t, "014")...)
	if got := c.Status(ctx); got != SchemaPending {
		t.Fatalf("en_attente garde OtherTTL : %q", got)
	}
	next()
	if got := c.Status(ctx); got != SchemaUpToDate {
		t.Fatalf("a jour : %q, attendu %q", got, SchemaUpToDate)
	}
	// Une version inconnue de l'API (base plus recente) ne change rien.
	if _, err := pool.Exec(ctx, `INSERT INTO schema_migrations (version) VALUES ('999_plus_tard')`); err != nil {
		t.Fatal(err)
	}
	clock = clock.Add(UpToDateTTL)
	if got := c.Status(ctx); got != SchemaUpToDate {
		t.Fatalf("base plus recente : %q", got)
	}

	// « a_jour » est garde UpToDateTTL (plus longtemps que OtherTTL), puis relu.
	if _, err := pool.Exec(ctx, `DELETE FROM schema_migrations WHERE version LIKE '015_%'`); err != nil {
		t.Fatal(err)
	}
	next()
	if got := c.Status(ctx); got != SchemaUpToDate {
		t.Fatalf("dans le delai du cache : %q", got)
	}
	clock = clock.Add(UpToDateTTL)
	if got := c.Status(ctx); got != SchemaPending {
		t.Fatalf("apres le cache : %q, attendu %q", got, SchemaPending)
	}
}

// versionsUpTo : numeros (NNN) des migrations embarquees jusqu'a upto.
func versionsUpTo(t *testing.T, upto string) []string {
	t.Helper()
	var out []string
	for _, v := range allVersions(t) {
		if v[:3] <= upto {
			out = append(out, v[:3])
		}
	}
	return out
}
