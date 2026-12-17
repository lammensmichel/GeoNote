package dbmigrate

import (
	"context"
	"errors"
	"io/fs"
	"sync"
	"time"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

// Etat du schema, tel que GET /api/v1/health le montre (ticket #80). Rien
// d'autre ne sort : ni nom de table ou de migration, ni URL, ni erreur.
const (
	SchemaUpToDate = "a_jour"     // toutes les migrations embarquees sont enregistrees
	SchemaPending  = "en_attente" // au moins une manque (ou pas de schema_migrations)
	SchemaUnknown  = "inconnu"    // lecture impossible : la sante reste « ok »
)

// StatusTimeout : duree maximale de la lecture de schema_migrations.
var StatusTimeout = 2 * time.Second

// UpToDateTTL : un resultat « a_jour » est garde ce temps par instance
// (/health est public ; le pool est petit).
var UpToDateTTL = 30 * time.Second

// OtherTTL : « en_attente » et « inconnu » sont gardes moins longtemps (la
// migration qui manque peut arriver a tout moment), mais assez pour qu'une
// rafale sur /health ne prenne pas tout le pool.
var OtherTTL = 5 * time.Second

// rowsQuerier : ce dont Checker a besoin (un *pgxpool.Pool convient).
type rowsQuerier interface {
	Query(ctx context.Context, sql string, args ...any) (pgx.Rows, error)
}

// Checker compare schema_migrations aux migrations embarquees dans l'API.
type Checker struct {
	q        rowsQuerier
	versions []string // embarquees, sans les donnees de test (comme Run)

	read sync.Mutex // une seule lecture en base a la fois par instance

	mu     sync.Mutex
	last   string    // dernier etat lu en base
	lastAt time.Time // quand
	now    func() time.Time
}

// NewChecker lit une fois les fichiers de fsys. Erreur si un fichier est
// invalide (la meme que Run).
func NewChecker(q rowsQuerier, fsys fs.FS) (*Checker, error) {
	files, err := load(fsys)
	if err != nil {
		return nil, err
	}
	v := make([]string, len(files))
	for i, f := range files {
		v[i] = f.version
	}
	return &Checker{q: q, versions: v, now: time.Now}, nil
}

// Status fait une seule lecture de schema_migrations. Une version presente
// en base mais pas dans les fichiers (API plus ancienne que la base) ne
// compte pas : seules les migrations embarquees doivent etre faites.
func (c *Checker) Status(ctx context.Context) string {
	if c == nil {
		return SchemaUnknown
	}
	if s, ok := c.cached(); ok {
		return s
	}
	// Les requetes qui arrivent pendant une lecture l'attendent (au plus
	// StatusTimeout) puis reprennent son resultat.
	c.read.Lock()
	defer c.read.Unlock()
	if s, ok := c.cached(); ok {
		return s
	}

	s := c.query(ctx)
	c.mu.Lock()
	c.last, c.lastAt = s, c.now()
	c.mu.Unlock()
	return s
}

// cached renvoie le dernier etat lu s'il est encore valable.
func (c *Checker) cached() (string, bool) {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.lastAt.IsZero() {
		return "", false
	}
	ttl := OtherTTL
	if c.last == SchemaUpToDate {
		ttl = UpToDateTTL
	}
	if c.now().Sub(c.lastAt) >= ttl {
		return "", false
	}
	return c.last, true
}

// query : une lecture de schema_migrations.
func (c *Checker) query(ctx context.Context) string {
	// Lecture partagee par les requetes en attente et gardee en cache :
	// elle ne s'arrete pas si le client qui l'a lancee se deconnecte.
	ctx, cancel := context.WithTimeout(context.WithoutCancel(ctx), StatusTimeout)
	defer cancel()

	rows, err := c.q.Query(ctx, `SELECT version FROM schema_migrations`)
	if err != nil {
		return statusFromErr(err)
	}
	applied, err := pgx.CollectRows(rows, pgx.RowTo[string])
	if err != nil {
		return statusFromErr(err)
	}
	return compare(c.versions, applied)
}

// compare : a_jour si chaque version embarquee est dans applied.
func compare(embedded, applied []string) string {
	done := make(map[string]bool, len(applied))
	for _, v := range applied {
		done[v] = true
	}
	for _, v := range embedded {
		if !done[v] {
			return SchemaPending
		}
	}
	return SchemaUpToDate
}

// statusFromErr : table absente (42P01) = aucune migration enregistree,
// donc en attente ; toute autre erreur = inconnu.
func statusFromErr(err error) string {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) && pgErr.Code == "42P01" {
		return SchemaPending
	}
	return SchemaUnknown
}
