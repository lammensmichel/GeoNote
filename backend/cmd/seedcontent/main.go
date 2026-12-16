// Command seedcontent imports the starter-content CSV files
// (docs/marketing/contenu-depart) as messages of the official GeoNote
// account (ticket #10). Guide: docs/contenu-depart.md.
//
//	go run ./cmd/seedcontent -author GeoNote fichier.csv...          # checks only
//	go run ./cmd/seedcontent -author GeoNote -apply fichier.csv...   # asks, then writes
//	go run ./cmd/seedcontent -author GeoNote -emit-sql migrations/016_contenu_depart.up.sql fichier.csv...
//
// Database: SEED_DATABASE_URL only (never DATABASE_URL, so a shell set up
// for something else cannot be written to by mistake). Without -apply
// nothing is written. With -apply it shows the target and asks before
// writing; -yes skips the question (CI). A file with one bad line is not
// imported at all. Running it twice adds nothing: a message already there
// (same author, text and point) is skipped.
//
// -emit-sql writes the same content as an additive data migration instead
// (ticket #79, docs/migrations.md): no database is used.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"time"

	"github.com/jackc/pgx/v5"

	"github.com/mimi6060/GeoNote/backend/internal/dbmigrate"
	"github.com/mimi6060/GeoNote/backend/internal/seedcontent"
)

func main() {
	author := flag.String("author", "", "nom d'utilisateur du compte officiel (role 'official')")
	apply := flag.Bool("apply", false, "ecrire dans la base (sans : verification seulement)")
	yes := flag.Bool("yes", false, "avec -apply : ne pas demander de confirmation (CI)")
	emitSQL := flag.String("emit-sql", "", "ecrire une migration SQL de donnees dans ce fichier (pas de base)")
	flag.Usage = func() {
		fmt.Fprintln(os.Stderr, "Usage : seedcontent -author GeoNote [-apply [-yes] | -emit-sql fichier.sql] fichier.csv...")
		flag.PrintDefaults()
	}
	flag.Parse()
	if *author == "" || flag.NArg() == 0 {
		flag.Usage()
		os.Exit(2)
	}
	if *emitSQL != "" && *apply {
		fmt.Fprintln(os.Stderr, "Erreur : -apply et -emit-sql ne vont pas ensemble")
		os.Exit(2)
	}
	if *emitSQL != "" {
		if err := emit(*author, *emitSQL, flag.Args()); err != nil {
			fmt.Fprintln(os.Stderr, "Erreur :", err)
			os.Exit(1)
		}
		return
	}
	if err := run(*author, *apply, *yes, flag.Args()); err != nil {
		fmt.Fprintln(os.Stderr, "Erreur :", err)
		os.Exit(1)
	}
}

type file struct {
	path string
	rows []seedcontent.Row
}

func run(author string, apply, yes bool, paths []string) error {
	now := time.Now()
	var files []file
	bad, total := false, 0
	for _, p := range paths {
		rows, warns, errs, err := parseFile(p, now)
		if err != nil {
			return err
		}
		for _, w := range warns {
			fmt.Printf("%s : %s (avertissement)\n", p, w)
		}
		for _, e := range errs {
			fmt.Printf("%s : %s\n", p, e)
		}
		if len(errs) > 0 {
			bad = true
		}
		fmt.Printf("%s : %d message(s) valides, %d erreur(s)\n", p, len(rows), len(errs))
		files = append(files, file{p, rows})
		total += len(rows)
	}
	if bad {
		return errors.New("corrigez les erreurs ci-dessus : rien n'a ete importe")
	}
	if !apply {
		fmt.Println("Verification terminee, rien n'a ete ecrit. Ajoutez -apply pour importer.")
		return nil
	}

	url := os.Getenv("SEED_DATABASE_URL")
	if url == "" {
		return errors.New("SEED_DATABASE_URL n'est pas defini")
	}
	ctx, cancel := context.WithTimeout(context.Background(), time.Minute)
	defer cancel()
	conn, err := pgx.Connect(ctx, url)
	if err != nil {
		return fmt.Errorf("connexion a la base : %w", err) // pgx never prints the password
	}
	defer conn.Close(context.Background())

	userID, err := officialAccount(ctx, conn, author)
	if err != nil {
		return err
	}
	fmt.Printf("Serveur %s, base %s ; auteur %s (%s)\n", conn.Config().Host, conn.Config().Database, author, userID)
	if !yes {
		question := fmt.Sprintf("Importer %d message(s) de %d fichier(s) dans cette base ?", total, len(files))
		if err := confirm(os.Stdin, os.Stdout, question); err != nil {
			return err
		}
	}
	// New deadline: the time spent answering does not count.
	importCtx, cancelImport := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancelImport()
	for _, f := range files {
		added, skipped, err := importFile(importCtx, conn, userID, f.rows)
		if err != nil {
			return fmt.Errorf("%s : %w (rien n'a ete importe pour ce fichier)", f.path, err)
		}
		fmt.Printf("%s : %d ajoute(s), %d deja present(s)\n", f.path, added, skipped)
	}
	return nil
}

// emit writes the migration of ticket #79. Same checks as the import: one
// bad line in any file and nothing is written. Files under a-relever/
// (positions not checked yet) are refused.
func emit(author, out string, paths []string) error {
	var files []seedcontent.File
	bad := false
	for _, p := range paths {
		if underToCheck(p) {
			return fmt.Errorf("%s : les fichiers de a-relever/ ne sont jamais importes", p)
		}
		rows, warns, errs, err := parseFile(p, time.Now())
		if err != nil {
			return err
		}
		for _, w := range warns {
			fmt.Printf("%s : %s (avertissement)\n", p, w)
		}
		for _, e := range errs {
			fmt.Printf("%s : %s\n", p, e)
		}
		if len(errs) > 0 {
			bad = true
		}
		fmt.Printf("%s : %d message(s) valides, %d erreur(s)\n", p, len(rows), len(errs))
		files = append(files, seedcontent.File{Name: filepath.Base(p), Rows: rows})
	}
	if bad {
		return errors.New("corrigez les erreurs ci-dessus : aucune migration n'a ete ecrite")
	}
	sql, err := seedcontent.MigrationSQL(author, files)
	if err != nil {
		return err
	}
	// The same check as the production migrations: a refused file would
	// never be applied there.
	if reasons := dbmigrate.CheckAdditive(sql); len(reasons) > 0 {
		return fmt.Errorf("la migration ne serait pas additive (%s) : un texte contient sans doute un mot SQL refuse ; importer ce fichier avec -apply", strings.Join(reasons, ", "))
	}
	// And the refusal of scripts/migrate.sh and dbmigrate (they handle the
	// transaction themselves).
	if txStatement.Match(sql) {
		return errors.New("la migration contient BEGIN, COMMIT, ROLLBACK, START TRANSACTION en debut de ligne ou CONCURRENTLY : importer ce fichier avec -apply")
	}
	if err := os.WriteFile(out, sql, 0o644); err != nil {
		return err
	}
	fmt.Printf("Migration ecrite : %s\n", out)
	return nil
}

// txStatement: same pattern as internal/dbmigrate (and scripts/migrate.sh).
var txStatement = regexp.MustCompile(`(?im)^[\t\v\f\r ]*(BEGIN|COMMIT|ROLLBACK|START[\t\v\f\r ]+TRANSACTION)[\t\v\f\r ]*;|CONCURRENTLY`)

func underToCheck(path string) bool {
	for _, part := range strings.Split(filepath.ToSlash(filepath.Clean(path)), "/") {
		if part == "a-relever" {
			return true
		}
	}
	return false
}

func parseFile(path string, now time.Time) ([]seedcontent.Row, []seedcontent.LineError, []seedcontent.LineError, error) {
	fh, err := os.Open(path)
	if err != nil {
		return nil, nil, nil, err
	}
	defer fh.Close()
	rows, warns, errs := seedcontent.Parse(fh, now)
	return rows, warns, errs, nil
}

// officialAccount returns the id of username, which must have the role
// 'official': the import never posts as an ordinary user.
func officialAccount(ctx context.Context, conn *pgx.Conn, username string) (string, error) {
	var id, role string
	err := conn.QueryRow(ctx,
		`SELECT id::text, role FROM users WHERE username = $1`, username).Scan(&id, &role)
	if errors.Is(err, pgx.ErrNoRows) {
		return "", fmt.Errorf("aucun compte %q", username)
	}
	if err != nil {
		return "", err
	}
	if role != "official" {
		return "", fmt.Errorf("le compte %q n'a pas le role 'official' (voir docs/contenu-depart.md)", username)
	}
	return id, nil
}

// insertSQL adds one public message that never expires (decision of 27/11
// in #18), unless the same author already has the same text at the same
// point (about 1 m): the import can be run again safely.
const insertSQL = `
INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT $1::uuid, $2::text, ST_SetSRID(ST_MakePoint($4::float8, $3::float8), 4326), 'public', $5::text[],
       $6::varchar, NULL, 50, $7::timestamptz, NULLIF($8::text, '')
WHERE NOT EXISTS (
    SELECT 1 FROM messages m
    WHERE m.user_id = $1::uuid AND m.content = $2::text
      AND ST_DWithin(m.location, ST_SetSRID(ST_MakePoint($4::float8, $3::float8), 4326), 0.00001)
)`

// importFile writes one file in a single transaction: all or nothing.
func importFile(ctx context.Context, conn *pgx.Conn, userID string, rows []seedcontent.Row) (added, skipped int, err error) {
	tx, err := conn.Begin(ctx)
	if err != nil {
		return 0, 0, err
	}
	defer tx.Rollback(context.Background()) // no-op after Commit

	for _, r := range rows {
		hashtags := r.Hashtags
		if hashtags == nil {
			hashtags = []string{}
		}
		tag, err := tx.Exec(ctx, insertSQL,
			userID, r.Content, r.Lat, r.Lng, hashtags, r.Type, r.ScheduledAt, r.Teaser)
		if err != nil {
			return 0, 0, fmt.Errorf("ligne %d : %w", r.Line, err)
		}
		if tag.RowsAffected() == 1 {
			added++
		} else {
			skipped++
		}
	}
	if err := tx.Commit(ctx); err != nil {
		return 0, 0, err
	}
	return added, skipped, nil
}
