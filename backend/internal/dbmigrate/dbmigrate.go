// Package dbmigrate applique au demarrage de l'API les migrations SQL qui
// manquent, comme scripts/migrate.sh --additive-only --hide-url : voie de
// secours quand le workflow « Migrate production » ne peut pas tourner
// (ticket #72, docs/migrations.md).
//
// Regles :
//   - meme table schema_migrations que scripts/migrate.sh ;
//   - seulement des migrations additives (CheckAdditive = check-additive.sh) :
//     une seule refusee et rien n'est applique ;
//   - jamais les donnees de test (NNN_seed_data) ;
//   - base qui a des tables mais aucune migration enregistree : rien
//     (il faut d'abord un --baseline a la main) ;
//   - chaque migration dans sa transaction, sous un verrou Postgres
//     (pg_advisory_xact_lock) : plusieurs instances qui demarrent ensemble
//     n'appliquent rien deux fois. Le verrou est lie a la transaction, donc
//     il marche aussi derriere un pooler (PgBouncer en mode transaction) ;
//   - le journal ne cite ni l'URL de la base ni le texte d'une erreur SQL
//     (il peut contenir des donnees) : seulement le fichier et le SQLSTATE.
//
// Un echec n'arrete jamais l'API : Run renvoie une erreur que main journalise.
package dbmigrate

import (
	"context"
	"errors"
	"fmt"
	"io/fs"
	"regexp"
	"sort"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

// lockKey : cle du verrou consultatif reservee a ces migrations (valeur
// arbitraire ; aucun autre code de GeoNote n'en prend).
const lockKey int64 = 7_202_612_110_072

// Conn : ce qu'il faut de la base (pgxpool.Pool ou pgx.Conn).
type Conn interface {
	Begin(ctx context.Context) (pgx.Tx, error)
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
}

// Result : ce que Run a fait.
type Result struct {
	Applied []string            // appliquees par cet appel, dans l'ordre
	Refused map[string][]string // migrations non additives -> raisons
}

// Erreurs renvoyees par Run (rien n'est applique dans les trois cas).
var (
	ErrNotAdditive   = errors.New("migration(s) non additive(s) : a appliquer par Michel, a la main (docs/migrations.md)")
	ErrNeedsBaseline = errors.New("la base a deja des tables mais aucune migration enregistree : faire d'abord scripts/migrate.sh --baseline=NNN (docs/migrations.md)")
	ErrBadFile       = errors.New("fichier de migration invalide")
)

// LockTimeout : attente maximale d'un verrou de table par une migration
// (comme migrate.sh) ; plutot echouer que bloquer l'API.
var LockTimeout = 10 * time.Second

var (
	validName = regexp.MustCompile(`^[0-9]{3}_[a-z0-9_]+$`)
	seedName  = regexp.MustCompile(`^[0-9]{3}_seed_data$`)
	// Meme refus que migrate.sh : la transaction est geree ici.
	txStatement = regexp.MustCompile(`(?im)^[\t\v\f\r ]*(BEGIN|COMMIT|ROLLBACK|START[\t\v\f\r ]+TRANSACTION)[\t\v\f\r ]*;|CONCURRENTLY`)
)

type file struct {
	version string
	sql     []byte
}

// load lit les NNN_sujet.up.sql de fsys, tries par nom, sans les donnees
// de test.
func load(fsys fs.FS) ([]file, error) {
	names, err := fs.Glob(fsys, "*.up.sql")
	if err != nil {
		return nil, err
	}
	sort.Strings(names)
	var files []file
	for _, name := range names {
		v := strings.TrimSuffix(name, ".up.sql")
		if !validName.MatchString(v) {
			return nil, fmt.Errorf("%w : %s (attendu : 008_mon_sujet.up.sql)", ErrBadFile, name)
		}
		b, err := fs.ReadFile(fsys, name)
		if err != nil {
			return nil, err
		}
		if txStatement.Match(b) {
			return nil, fmt.Errorf("%w : %s contient BEGIN/COMMIT ou CONCURRENTLY", ErrBadFile, name)
		}
		if seedName.MatchString(v) {
			continue
		}
		files = append(files, file{version: v, sql: b})
	}
	return files, nil
}

// state : versions enregistrees et presence de la table users.
type state struct {
	hasTable bool
	hasUsers bool
	applied  map[string]bool
}

type querier interface {
	QueryRow(ctx context.Context, sql string, args ...any) pgx.Row
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
}

func readState(ctx context.Context, q querier) (state, error) {
	s := state{applied: map[string]bool{}}
	if err := q.QueryRow(ctx, `SELECT to_regclass('public.schema_migrations') IS NOT NULL,
		to_regclass('public.users') IS NOT NULL`).Scan(&s.hasTable, &s.hasUsers); err != nil {
		return s, err
	}
	if !s.hasTable {
		return s, nil
	}
	rows, err := q.Query(ctx, `SELECT version FROM schema_migrations`)
	if err != nil {
		return s, err
	}
	versions, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		return s, err
	}
	for _, v := range versions {
		s.applied[v] = true
	}
	return s, nil
}

// pending : migrations a faire, ou une erreur si rien ne doit etre applique.
func pending(files []file, s state) ([]file, map[string][]string, error) {
	if len(s.applied) == 0 && s.hasUsers {
		return nil, nil, ErrNeedsBaseline
	}
	var todo []file
	refused := map[string][]string{}
	for _, f := range files {
		if s.applied[f.version] {
			continue
		}
		todo = append(todo, f)
		if r := CheckAdditive(f.sql); len(r) > 0 {
			refused[f.version] = r
		}
	}
	if len(refused) > 0 {
		return nil, refused, ErrNotAdditive
	}
	return todo, nil, nil
}

// Run applique les migrations additives de fsys qui manquent. logf recoit
// une ligne par migration appliquee ou refusee (jamais l'URL ni de donnee).
func Run(ctx context.Context, db Conn, fsys fs.FS, logf func(format string, args ...any)) (Result, error) {
	var res Result
	files, err := load(fsys)
	if err != nil {
		return res, err
	}

	// Chemin rapide, sans verrou : base a jour = une seule lecture.
	s, err := readState(ctx, db)
	if err != nil {
		return res, safeErr("lecture de schema_migrations", err)
	}
	todo, refused, err := pending(files, s)
	if err != nil {
		res.Refused = refused
		logRefused(logf, refused)
		return res, err
	}
	if len(todo) == 0 {
		return res, nil
	}

	// Une transaction par migration ; tout est relu sous le verrou, car une
	// autre instance a pu avancer entre-temps.
	for range todo {
		v, refused, err := applyNext(ctx, db, files, logf)
		if err != nil {
			res.Refused = refused
			return res, err
		}
		if v == "" {
			break
		}
		res.Applied = append(res.Applied, v)
		logf("[migrations] appliquee : %s", v)
	}
	return res, nil
}

// applyNext applique la premiere migration qui manque, sous le verrou.
// Renvoie "" s'il n'y a plus rien a faire.
func applyNext(ctx context.Context, db Conn, files []file, logf func(string, ...any)) (string, map[string][]string, error) {
	tx, err := db.Begin(ctx)
	if err != nil {
		return "", nil, safeErr("ouverture de transaction", err)
	}
	defer tx.Rollback(ctx) //nolint:errcheck // sans effet apres Commit

	if _, err := tx.Exec(ctx, `SELECT pg_advisory_xact_lock($1)`, lockKey); err != nil {
		return "", nil, safeErr("verrou", err)
	}
	s, err := readState(ctx, tx)
	if err != nil {
		return "", nil, safeErr("lecture de schema_migrations", err)
	}
	todo, refused, err := pending(files, s)
	if err != nil {
		logRefused(logf, refused)
		return "", refused, err
	}
	if len(todo) == 0 {
		return "", nil, nil
	}
	f := todo[0]

	if !s.hasTable {
		if _, err := tx.Exec(ctx, `CREATE TABLE IF NOT EXISTS schema_migrations (
			version TEXT PRIMARY KEY,
			applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
		)`); err != nil {
			return "", nil, safeErr("creation de schema_migrations", err)
		}
	}
	// Apres le verrou consultatif : lock_timeout ne limite que les verrous
	// de tables pris par la migration.
	if _, err := tx.Exec(ctx, fmt.Sprintf(`SET LOCAL lock_timeout = '%dms'`, LockTimeout.Milliseconds())); err != nil {
		return "", nil, safeErr("lock_timeout", err)
	}
	if _, err := tx.Exec(ctx, `SET LOCAL client_min_messages = warning`); err != nil {
		return "", nil, safeErr("client_min_messages", err)
	}
	// Sans argument : protocole simple, plusieurs instructions permises.
	if _, err := tx.Exec(ctx, string(f.sql)); err != nil {
		return "", nil, safeErr(f.version+" a echoue, rien n'est garde de cette migration", err)
	}
	if _, err := tx.Exec(ctx, `INSERT INTO schema_migrations (version) VALUES ($1)`, f.version); err != nil {
		return "", nil, safeErr("enregistrement de "+f.version, err)
	}
	if err := tx.Commit(ctx); err != nil {
		return "", nil, safeErr("validation de "+f.version, err)
	}
	return f.version, nil, nil
}

func logRefused(logf func(string, ...any), refused map[string][]string) {
	versions := make([]string, 0, len(refused))
	for v := range refused {
		versions = append(versions, v)
	}
	sort.Strings(versions)
	for _, v := range versions {
		logf("[migrations] refusee : %s : %s", v, strings.Join(refused[v], ", "))
	}
}

// safeErr ne garde d'une erreur Postgres que son code SQLSTATE : le message
// peut citer des donnees, une erreur de connexion l'hote ou l'utilisateur.
func safeErr(step string, err error) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) {
		return fmt.Errorf("%s (SQLSTATE %s)", step, pgErr.Code)
	}
	if errors.Is(err, context.DeadlineExceeded) || errors.Is(err, context.Canceled) {
		return fmt.Errorf("%s : delai depasse", step)
	}
	return fmt.Errorf("%s : erreur de connexion (detail masque)", step)
}
