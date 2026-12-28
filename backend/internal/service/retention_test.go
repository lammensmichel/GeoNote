package service

import (
	"context"
	"errors"
	"fmt"
	"strings"
	"sync"
	"testing"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
)

type retentionFake struct {
	mu        sync.Mutex
	claimed   bool
	claimErr  error
	purgeN    int64
	purgeMore bool
	purgeErr  error
	panicky   bool
	purges    int
	finished  []string
	logs      []string
}

func (f *retentionFake) job() *RetentionJob {
	return &RetentionJob{
		claim: func(context.Context) (bool, error) { return f.claimed, f.claimErr },
		purge: func(context.Context) (int64, bool, error) {
			f.mu.Lock()
			f.purges++
			f.mu.Unlock()
			if f.panicky {
				panic("boom: secret-host.example")
			}
			return f.purgeN, f.purgeMore, f.purgeErr
		},
		finish: func(_ context.Context, n int64, code string) error {
			f.mu.Lock()
			defer f.mu.Unlock()
			f.finished = append(f.finished, fmt.Sprintf("%d/%s", n, code))
			return nil
		},
		logf: func(format string, args ...any) {
			f.mu.Lock()
			defer f.mu.Unlock()
			f.logs = append(f.logs, fmt.Sprintf(format, args...))
		},
		Every:      24 * time.Hour,
		Check:      time.Hour,
		FirstDelay: time.Millisecond,
		Timeout:    time.Second,
	}
}

func (f *retentionFake) allLogs() string {
	f.mu.Lock()
	defer f.mu.Unlock()
	return strings.Join(f.logs, "\n")
}

func TestRetentionNotDue(t *testing.T) {
	f := &retentionFake{}
	f.job().RunOnce(context.Background())
	if f.purges != 0 || len(f.finished) != 0 || len(f.logs) != 0 {
		t.Fatalf("rien ne devait se passer : %+v", f)
	}
}

func TestRetentionClaimErrorHidesText(t *testing.T) {
	f := &retentionFake{claimErr: &pgconn.PgError{Code: "42P01", Message: "relation maintenance_runs secret"}}
	f.job().RunOnce(context.Background())
	if f.purges != 0 {
		t.Fatal("effacement lance sans reservation")
	}
	if got := f.allLogs(); !strings.Contains(got, "42P01") || strings.Contains(got, "secret") {
		t.Fatalf("journal = %q", got)
	}
}

func TestRetentionRunsAndRecords(t *testing.T) {
	f := &retentionFake{claimed: true, purgeN: 1200, purgeMore: true}
	f.job().RunOnce(context.Background())
	if f.purges != 1 || strings.Join(f.finished, ",") != "1200/" {
		t.Fatalf("purges=%d finished=%v", f.purges, f.finished)
	}
	if got := f.allLogs(); !strings.Contains(got, "1200 message(s)") || !strings.Contains(got, "passage suivant") {
		t.Fatalf("journal = %q", got)
	}
}

func TestRetentionFailureRecordsCodeOnly(t *testing.T) {
	f := &retentionFake{claimed: true, purgeN: 500, purgeErr: fmt.Errorf("lot 2: %w", &pgconn.PgError{Code: "40P01", Detail: "Key (id)=(abc) secret"})}
	f.job().RunOnce(context.Background())
	if strings.Join(f.finished, ",") != "500/40P01" {
		t.Fatalf("finished = %v", f.finished)
	}
	if got := f.allLogs(); !strings.Contains(got, "40P01") || strings.Contains(got, "secret") || strings.Contains(got, "abc") {
		t.Fatalf("journal = %q", got)
	}
}

func TestRetentionOtherErrorIsNotConnectionLost(t *testing.T) {
	f := &retentionFake{claimed: true, purgeErr: errors.New("days = 3 : secret")}
	f.job().RunOnce(context.Background())
	got := f.allLogs()
	if strings.Contains(got, "connexion") || strings.Contains(got, "secret") || !strings.Contains(got, "erreur inattendue") {
		t.Fatalf("journal = %q", got)
	}
	if strings.Join(f.finished, ",") != "0/other" {
		t.Fatalf("finished = %v", f.finished)
	}
}

func TestRetentionPanicIsContained(t *testing.T) {
	f := &retentionFake{claimed: true, panicky: true}
	f.job().RunOnce(context.Background()) // ne doit pas faire tomber le test
	if got := f.allLogs(); !strings.Contains(got, "panique") || strings.Contains(got, "secret-host") {
		t.Fatalf("journal = %q", got)
	}
}

func TestRetentionStartStops(t *testing.T) {
	f := &retentionFake{claimed: true}
	j := f.job()
	j.Check = 5 * time.Millisecond
	ctx, cancel := context.WithCancel(context.Background())
	done := j.Start(ctx)
	deadline := time.Now().Add(2 * time.Second)
	for {
		f.mu.Lock()
		n := f.purges
		f.mu.Unlock()
		if n >= 2 {
			break
		}
		if time.Now().After(deadline) {
			t.Fatalf("seulement %d passage(s)", n)
		}
		time.Sleep(time.Millisecond)
	}
	cancel()
	select {
	case <-done:
	case <-time.After(2 * time.Second):
		t.Fatal("la goroutine ne s'arrete pas")
	}
	f.mu.Lock()
	n := f.purges
	f.mu.Unlock()
	time.Sleep(30 * time.Millisecond)
	f.mu.Lock()
	defer f.mu.Unlock()
	if f.purges != n {
		t.Fatalf("la tache continue apres l'arret (%d -> %d)", n, f.purges)
	}
}
