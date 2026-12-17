package dbmigrate

import (
	"context"
	"errors"
	"sync"
	"sync/atomic"
	"testing"
	"testing/fstest"
	"time"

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

// countingQuerier compte les lectures et met delay a repondre (erreur).
type countingQuerier struct {
	calls atomic.Int32
	delay time.Duration
}

func (q *countingQuerier) Query(context.Context, string, ...any) (pgx.Rows, error) {
	q.calls.Add(1)
	time.Sleep(q.delay)
	return nil, errors.New("indisponible")
}

// « inconnu » (comme « en_attente ») est garde OtherTTL, et une rafale de
// requetes ne fait qu'une seule lecture (#84, relecture du directeur).
func TestCheckerStatusCacheAndSingleRead(t *testing.T) {
	q := &countingQuerier{delay: 50 * time.Millisecond}
	c, err := NewChecker(q, fstest.MapFS{"001_init.up.sql": {Data: []byte("SELECT 1;")}})
	if err != nil {
		t.Fatal(err)
	}
	clock := time.Now()
	var clockMu sync.Mutex
	c.now = func() time.Time { clockMu.Lock(); defer clockMu.Unlock(); return clock }

	var wg sync.WaitGroup
	for i := 0; i < 20; i++ {
		wg.Add(1)
		go func() {
			defer wg.Done()
			if got := c.Status(context.Background()); got != SchemaUnknown {
				t.Errorf("rafale : %q", got)
			}
		}()
	}
	wg.Wait()
	if n := q.calls.Load(); n != 1 {
		t.Fatalf("rafale : %d lectures, attendu 1", n)
	}

	clockMu.Lock()
	clock = clock.Add(OtherTTL - time.Second)
	clockMu.Unlock()
	c.Status(context.Background())
	if n := q.calls.Load(); n != 1 {
		t.Fatalf("dans le delai : %d lectures, attendu 1", n)
	}
	clockMu.Lock()
	clock = clock.Add(time.Second)
	clockMu.Unlock()
	c.Status(context.Background())
	if n := q.calls.Load(); n != 2 {
		t.Fatalf("apres OtherTTL : %d lectures, attendu 2", n)
	}
}
