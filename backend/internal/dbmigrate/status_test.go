package dbmigrate

import (
	"context"
	"errors"
	"testing"
	"testing/fstest"

	"github.com/jackc/pgx/v5"
	"github.com/jackc/pgx/v5/pgconn"
)

func TestCompare(t *testing.T) {
	cases := []struct {
		embedded, applied []string
		want              string
	}{
		{[]string{"001_a", "002_b"}, []string{"001_a", "002_b"}, SchemaUpToDate},
		{[]string{"001_a", "002_b"}, []string{"002_b", "001_a", "003_c"}, SchemaUpToDate}, // base plus recente
		{[]string{"001_a", "002_b"}, []string{"001_a"}, SchemaPending},
		{[]string{"001_a", "002_b"}, nil, SchemaPending},
		{nil, nil, SchemaUpToDate},
	}
	for _, c := range cases {
		if got := compare(c.embedded, c.applied); got != c.want {
			t.Errorf("compare(%v, %v) = %q, attendu %q", c.embedded, c.applied, got, c.want)
		}
	}
}

func TestStatusFromErr(t *testing.T) {
	if got := statusFromErr(&pgconn.PgError{Code: "42P01"}); got != SchemaPending {
		t.Errorf("table absente : %q", got)
	}
	if got := statusFromErr(&pgconn.PgError{Code: "42501"}); got != SchemaUnknown {
		t.Errorf("droits refuses : %q", got)
	}
	if got := statusFromErr(context.DeadlineExceeded); got != SchemaUnknown {
		t.Errorf("delai : %q", got)
	}
}

type failingQuerier struct{ err error }

func (f failingQuerier) Query(context.Context, string, ...any) (pgx.Rows, error) {
	return nil, f.err
}

func TestCheckerStatusErrors(t *testing.T) {
	var nilChecker *Checker
	if got := nilChecker.Status(context.Background()); got != SchemaUnknown {
		t.Errorf("checker nil : %q", got)
	}
	fsys := fstest.MapFS{
		"001_init.up.sql":      {Data: []byte("SELECT 1;")},
		"002_seed_data.up.sql": {Data: []byte("SELECT 1;")},
	}
	c, err := NewChecker(failingQuerier{errors.New("dial tcp secret-host:5432")}, fsys)
	if err != nil {
		t.Fatal(err)
	}
	if len(c.versions) != 1 || c.versions[0] != "001_init" {
		t.Fatalf("versions = %v (sans les donnees de test)", c.versions)
	}
	if got := c.Status(context.Background()); got != SchemaUnknown {
		t.Errorf("erreur de connexion : %q", got)
	}
	if _, err := NewChecker(failingQuerier{}, fstest.MapFS{"bad.up.sql": {Data: []byte("x")}}); !errors.Is(err, ErrBadFile) {
		t.Errorf("fichier invalide : err = %v", err)
	}
}
