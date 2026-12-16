package seedcontent

import (
	"bytes"
	"errors"
	"fmt"
	"regexp"
	"strconv"
	"strings"
	"time"
)

// File is one checked CSV file, ready to be written as SQL.
type File struct {
	Name string // base name only, written in a comment (e.g. "namur.csv")
	Rows []Row
}

// OfficialEmail is the address of the official account that the migration
// creates when none exists. The .invalid domain is reserved (RFC 2606):
// no mail can ever be delivered to it, and nobody can sign in with it
// (empty password).
const OfficialEmail = "officiel@geonote.invalid"

var usernameRe = regexp.MustCompile(`^[a-zA-Z0-9_]{3,30}$`)

// MigrationSQL writes the starter content as a data migration (ticket #79):
// the same rows, values and duplicate rule as `seedcontent -apply`, but in
// plain SQL that the production migrations (workflow migrate-prod, or the
// API at startup) can apply without anyone holding the database URL.
//
// Only INSERTs: it must pass scripts/check-additive.sh (the caller checks
// it with dbmigrate.CheckAdditive). Running it twice, or running the
// import after it, adds nothing:
//   - the official account is created (username author, OfficialEmail,
//     empty password = password sign-in refused) only if no account has the
//     role 'official' yet and the name and address are free;
//   - every message goes to the oldest official account; if there is none
//     (name taken by someone else), nothing is inserted;
//   - a message is skipped when the same author already has the same text
//     at the same point (about 1 m), like the import;
//   - a capsule whose date has passed when the migration runs is skipped
//     (it would be revealed at once), like the import.
//
// The output does not depend on the time it is written: generating it
// twice from the same files gives the same bytes.
func MigrationSQL(author string, files []File) ([]byte, error) {
	if !usernameRe.MatchString(author) {
		return nil, fmt.Errorf("nom du compte officiel invalide : %q (3 a 30 lettres, chiffres ou _)", author)
	}
	var b bytes.Buffer
	b.WriteString("-- Contenu de depart du compte officiel GeoNote (tickets #18 et #79).\n")
	b.WriteString("-- FICHIER GENERE, ne pas modifier a la main. Commande et regles :\n")
	b.WriteString("-- docs/migrations.md, section « Contenu de depart par migration ».\n")
	b.WriteString("-- Une fois fusionnee, cette migration ne change plus : une correction du\n")
	b.WriteString("-- contenu passe par seedcontent (docs/contenu-depart.md).\n")
	b.WriteString("--\n")
	b.WriteString("-- Additive : seulement des INSERT. Relancer cette migration, ou lancer\n")
	b.WriteString("-- ensuite seedcontent -apply, n'ajoute rien (meme regle de doublon).\n")
	b.WriteString("-- Messages publics qui n'expirent pas ; mysteres : rayon 50 m et accroche.\n")
	b.WriteString("-- Fichiers lus :")
	total := 0
	for _, f := range files {
		fmt.Fprintf(&b, " %s (%d)", safeComment(f.Name), len(f.Rows))
		total += len(f.Rows)
	}
	fmt.Fprintf(&b, " ; total %d message(s).\n\n", total)

	b.WriteString("-- Compte officiel : cree seulement si aucun compte n'a le role 'official'.\n")
	b.WriteString("-- Pas de mot de passe (connexion refusee), adresse en .invalid (aucun\n")
	b.WriteString("-- courrier possible). Nom ou adresse deja pris : rien n'est cree, et les\n")
	b.WriteString("-- messages ci-dessous ne sont pas inseres non plus.\n")
	fmt.Fprintf(&b, "INSERT INTO users (username, email, password_hash, role)\nSELECT %s, %s, '', 'official'\n",
		quote(author), quote(OfficialEmail))
	b.WriteString("WHERE NOT EXISTS (SELECT 1 FROM users WHERE role = 'official')\nON CONFLICT DO NOTHING;\n")

	for _, f := range files {
		fmt.Fprintf(&b, "\n-- %s\n", safeComment(f.Name))
		for _, r := range f.Rows {
			if err := writeRow(&b, r); err != nil {
				return nil, fmt.Errorf("%s : ligne %d : %w", f.Name, r.Line, err)
			}
		}
	}
	return b.Bytes(), nil
}

// rowSQL: one statement per message, so a message repeated in two files is
// skipped like the import does (each statement sees the previous ones).
const rowSQL = `INSERT INTO messages (user_id, content, location, visibility, hashtags,
                      message_type, expires_at, mystery_radius, scheduled_at, teaser)
SELECT o.id, v.content, v.pt, 'public', v.tags, v.typ, NULL, 50, v.sched, v.teaser
FROM (SELECT id FROM users WHERE role = 'official' ORDER BY created_at, id LIMIT 1) AS o,
     (VALUES (%s, ST_SetSRID(ST_MakePoint(%s, %s), 4326), %s, %s, %s, %s))
       AS v (content, pt, tags, typ, sched, teaser)
WHERE (v.sched IS NULL OR v.sched > NOW())
  AND NOT EXISTS (SELECT 1 FROM messages m
                  WHERE m.user_id = o.id AND m.content = v.content
                    AND ST_DWithin(m.location, v.pt, 0.00001));
`

func writeRow(b *bytes.Buffer, r Row) error {
	content, err := literal(r.Content)
	if err != nil {
		return fmt.Errorf("texte : %w", err)
	}
	tags := "ARRAY[]::text[]"
	if len(r.Hashtags) > 0 {
		q := make([]string, len(r.Hashtags))
		for i, t := range r.Hashtags {
			if q[i], err = literal(t); err != nil {
				return fmt.Errorf("hashtag : %w", err)
			}
		}
		tags = "ARRAY[" + strings.Join(q, ", ") + "]::text[]"
	}
	sched := "NULL::timestamptz"
	if r.ScheduledAt != nil {
		sched = quote(r.ScheduledAt.Format(time.RFC3339)) + "::timestamptz"
	}
	teaser := "NULL::text"
	if r.Teaser != "" {
		if teaser, err = literal(r.Teaser); err != nil {
			return fmt.Errorf("accroche : %w", err)
		}
		teaser += "::text"
	}
	switch r.Type {
	case "standard", "mystery", "capsule":
	default:
		return fmt.Errorf("type inconnu : %q", r.Type)
	}
	fmt.Fprintf(b, rowSQL, content+"::text", num(r.Lng), num(r.Lat), tags, quote(r.Type)+"::text", sched, teaser)
	return nil
}

func num(f float64) string { return strconv.FormatFloat(f, 'f', -1, 64) }

// literal quotes s as a standard SQL string. Characters that the additive
// check refuses anywhere in a migration (backslash, $) or that PostgreSQL
// refuses (NUL) are an error: such a line must go through seedcontent
// -apply instead.
func literal(s string) (string, error) {
	if strings.ContainsAny(s, "\\$\x00") {
		return "", errors.New("contient \\, $ ou un octet nul : impossible dans une migration (utiliser seedcontent -apply)")
	}
	return quote(s), nil
}

func quote(s string) string { return "'" + strings.ReplaceAll(s, "'", "''") + "'" }

// safeComment keeps a file name on one comment line without characters
// the additive check could misread.
func safeComment(s string) string {
	return strings.Map(func(r rune) rune {
		if r == '\n' || r == '\r' || r == '\\' || r == '$' || r == '*' || r == '/' {
			return '_'
		}
		return r
	}, s)
}
