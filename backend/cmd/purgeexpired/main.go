// Command purgeexpired erases the messages expired for more than 30 days,
// with their position, comments, likes, reactions, unlocks and reports
// (ticket #4: promise of the privacy policy). Messages without expiry
// (starter content) and messages of a sponsored campaign are kept.
//
//	go run ./cmd/purgeexpired -dry-run   # counts only, writes nothing
//	go run ./cmd/purgeexpired            # erases
//
// Database: PURGE_DATABASE_URL only (never DATABASE_URL, so a shell set up
// for something else cannot be written to by mistake). In production it is
// run once a day by the workflow purge-expired-prod (docs/deploiement.md).
// The output never shows the database, a message or a SQL error text: only
// counts and SQLSTATE codes (the log of a public repository is public).
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"os"
	"time"

	"github.com/jackc/pgx/v5/pgconn"
	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

func main() {
	days := flag.Int("days", repository.MinRetentionDays, "jours apres l'expiration avant l'effacement (30 au moins)")
	batch := flag.Int("batch", 500, "messages effaces par requete (1 a 5000)")
	maxBatches := flag.Int("max-batches", 200, "requetes au plus par passage (le reste attend le passage suivant)")
	dryRun := flag.Bool("dry-run", false, "compter seulement, ne rien effacer")
	flag.Parse()
	if err := repository.CheckRetention(*days, *batch); err != nil {
		fmt.Fprintln(os.Stderr, "Erreur :", err)
		os.Exit(2)
	}
	if *maxBatches < 1 {
		fmt.Fprintln(os.Stderr, "Erreur : -max-batches doit valoir 1 au moins")
		os.Exit(2)
	}
	if err := run(*days, *batch, *maxBatches, *dryRun); err != nil {
		fmt.Fprintln(os.Stderr, "Erreur :", err)
		os.Exit(1)
	}
}

func run(days, batch, maxBatches int, dryRun bool) error {
	url := os.Getenv("PURGE_DATABASE_URL")
	if url == "" {
		return errors.New("PURGE_DATABASE_URL n'est pas defini")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 8*time.Minute)
	defer cancel()
	cfg, err := pgxpool.ParseConfig(url)
	if err != nil {
		return errors.New("PURGE_DATABASE_URL illisible")
	}
	cfg.MaxConns = 1
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return errors.New("connexion a la base impossible")
	}
	defer pool.Close()

	if dryRun {
		n, err := repository.CountExpiredMessages(ctx, pool, days)
		if err != nil {
			return safe(err)
		}
		fmt.Printf("%d message(s) expire(s) depuis plus de %d jours a effacer (rien n'a ete efface).\n", n, days)
		return nil
	}
	n, err := repository.PurgeExpiredMessages(ctx, pool, days, batch, maxBatches)
	if err != nil {
		return fmt.Errorf("%w (%d message(s) deja efface(s))", safe(err), n)
	}
	fmt.Printf("%d message(s) expire(s) depuis plus de %d jours efface(s).\n", n, days)
	if n == int64(batch)*int64(maxBatches) {
		fmt.Println("Limite du passage atteinte : la suite sera effacee au passage suivant.")
	}
	return nil
}

// safe keeps only what may appear in a public log: the SQLSTATE code of a
// database error, never its text (it may quote data or name the server).
func safe(err error) error {
	var pgErr *pgconn.PgError
	if errors.As(err, &pgErr) {
		return fmt.Errorf("erreur de la base (SQLSTATE %s)", pgErr.Code)
	}
	if errors.Is(err, context.DeadlineExceeded) {
		return errors.New("delai depasse")
	}
	return errors.New("connexion a la base perdue")
}
