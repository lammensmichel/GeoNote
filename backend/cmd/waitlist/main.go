// Command waitlist prepares the launch e-mail to the site's waiting list and
// erases the list once it is sent (ticket #109, promise of the site's privacy
// text: one e-mail, with a one-click unsubscribe link, then the list is erased).
//
//	go run ./cmd/waitlist links -base https://geo-note-pi.vercel.app > liens.csv
//	go run ./cmd/waitlist count
//	go run ./cmd/waitlist purge -before <date printed by links>   # asks first; -yes skips the question
//
// purge erases only the people signed up at the latest at -before, the date
// links prints: someone who signs up after the links were made is not erased
// without having had the e-mail.
// links writes a CSV (email,locale,unsubscribe_url) to stdout: personal data,
// run it on your own computer only, never in a workflow, and delete the file
// after sending. Database: WAITLIST_DATABASE_URL only (never DATABASE_URL, so
// a shell set up for something else is not used by mistake). The output never
// shows the database or a SQL error text.
package main

import (
	"context"
	"encoding/csv"
	"errors"
	"flag"
	"fmt"
	"io"
	"net/url"
	"os"
	"strings"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

const usage = `Utilisation :
  go run ./cmd/waitlist links -base <adresse de l'API>   liens de desinscription (CSV sur la sortie)
  go run ./cmd/waitlist count                          nombre d'inscrits
  go run ./cmd/waitlist purge -before <date> [-yes]    efface les inscrits jusqu'a cette date (donnee par links), apres l'e-mail`

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, usage)
		os.Exit(2)
	}
	cmd, args := os.Args[1], os.Args[2:]
	fs := flag.NewFlagSet(cmd, flag.ExitOnError)
	base := fs.String("base", "", "adresse de l'API de production, ex. https://geo-note-pi.vercel.app (links)")
	yes := fs.Bool("yes", false, "ne pas poser la question avant d'effacer (purge)")
	beforeFlag := fs.String("before", "", "date donnee par links (purge) : efface les inscrits jusqu'a cette date")
	_ = fs.Parse(args)

	var err error
	switch cmd {
	case "links":
		if err = checkBase(*base); err == nil {
			err = withPool(func(ctx context.Context, pool *pgxpool.Pool) error {
				entries, err := repository.ListWaitlist(ctx, pool)
				if err != nil {
					return errors.New("lecture de la liste impossible")
				}
				written, skipped, err := writeLinks(os.Stdout, *base, entries)
				if err != nil {
					return err
				}
				fmt.Fprintf(os.Stderr, "%d lien(s) ecrit(s). Donnees personnelles : ne pas publier, effacer le fichier apres l'envoi.\n", written)
				if skipped > 0 {
					fmt.Fprintf(os.Stderr, "%d adresse(s) commencant par = + - @ laissee(s) de cote (risque de formule dans un tableur) : a traiter a la main.\n", skipped)
				}
				if c := cutoff(entries); !c.IsZero() {
					fmt.Fprintf(os.Stderr, "Apres l'envoi : go run ./cmd/waitlist purge -before %s\n", c.Format(time.RFC3339Nano))
				}
				return nil
			})
		}
	case "count":
		err = withPool(func(ctx context.Context, pool *pgxpool.Pool) error {
			n, err := repository.CountWaitlist(ctx, pool, time.Time{})
			if err != nil {
				return errors.New("comptage impossible")
			}
			fmt.Printf("%d inscrit(s) sur la liste d'attente.\n", n)
			return nil
		})
	case "purge":
		err = purge(*beforeFlag, *yes)
	default:
		fmt.Fprintln(os.Stderr, usage)
		os.Exit(2)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "Erreur :", err)
		os.Exit(1)
	}
}

// purge counts, asks, then erases in a second connection: the time spent
// answering does not count against the query timeout.
func purge(beforeFlag string, yes bool) error {
	before, err := time.Parse(time.RFC3339Nano, beforeFlag)
	if err != nil {
		return errors.New("-before doit etre la date donnee par links (ex. 2027-01-04T09:00:00.123456Z)")
	}
	var n, total int64
	err = withPool(func(ctx context.Context, pool *pgxpool.Pool) error {
		var err error
		if n, err = repository.CountWaitlist(ctx, pool, before); err != nil {
			return errors.New("comptage impossible")
		}
		if total, err = repository.CountWaitlist(ctx, pool, time.Time{}); err != nil {
			return errors.New("comptage impossible")
		}
		return nil
	})
	if err != nil {
		return err
	}
	if !yes {
		q := fmt.Sprintf("Base %s : effacer %d inscrit(s) sur %d (inscrits jusqu'au %s) ? A faire seulement apres l'envoi de l'e-mail de lancement.",
			dbHost(), n, total, before.Format(time.RFC3339))
		if err := confirm(os.Stdin, os.Stderr, q); err != nil {
			return err
		}
	}
	return withPool(func(ctx context.Context, pool *pgxpool.Pool) error {
		done, err := repository.PurgeWaitlist(ctx, pool, before)
		if err != nil {
			return errors.New("effacement impossible : rien n'a ete efface")
		}
		fmt.Printf("%d inscrit(s) efface(s).\n", done)
		if left := total - done; left > 0 {
			fmt.Printf("%d inscrit(s) apres cette date garde(s) : ils n'ont pas recu l'e-mail.\n", left)
		}
		return nil
	})
}

// cutoff: the latest sign-up date of the links written.
func cutoff(entries []repository.WaitlistEntry) time.Time {
	var c time.Time
	for _, e := range entries {
		if e.CreatedAt.After(c) {
			c = e.CreatedAt
		}
	}
	return c
}

// dbHost: the database host name only (never the user or the password), so
// the question shows which database is about to be erased.
func dbHost() string {
	cfg, err := pgxpool.ParseConfig(os.Getenv("WAITLIST_DATABASE_URL"))
	if err != nil || cfg.ConnConfig.Host == "" {
		return "?"
	}
	return cfg.ConnConfig.Host
}

// checkBase: an https address without path, query or credentials
// (http allowed only for localhost, to try it with docker compose).
func checkBase(base string) error {
	u, err := url.Parse(base)
	if base == "" || err != nil || u.Host == "" || u.User != nil || u.RawQuery != "" || u.Fragment != "" ||
		strings.Trim(u.Path, "/") != "" {
		return errors.New("-base doit etre l'adresse de l'API, ex. https://geo-note-pi.vercel.app")
	}
	local := u.Hostname() == "localhost" || u.Hostname() == "127.0.0.1"
	if u.Scheme != "https" && !(u.Scheme == "http" && local) {
		return errors.New("-base doit commencer par https://")
	}
	return nil
}

// writeLinks writes one CSV line per person: email, locale, unsubscribe link.
// An address starting with = + - @ (valid, but read as a formula by a
// spreadsheet) is left out and counted in skipped.
func writeLinks(out io.Writer, base string, entries []repository.WaitlistEntry) (written, skipped int, err error) {
	w := csv.NewWriter(out)
	_ = w.Write([]string{"email", "locale", "unsubscribe_url"})
	for _, e := range entries {
		if e.Email == "" || strings.ContainsRune("=+-@\t\r", rune(e.Email[0])) {
			skipped++
			continue
		}
		locale := e.Locale
		if !model.WaitlistLocales[locale] {
			locale = "fr"
		}
		_ = w.Write([]string{e.Email, locale, model.WaitlistUnsubscribeURL(base, e.ID, locale)})
		written++
	}
	w.Flush()
	return written, skipped, w.Error()
}

func withPool(fn func(context.Context, *pgxpool.Pool) error) error {
	dsn := os.Getenv("WAITLIST_DATABASE_URL")
	if dsn == "" {
		return errors.New("WAITLIST_DATABASE_URL n'est pas defini")
	}
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Minute)
	defer cancel()
	cfg, err := pgxpool.ParseConfig(dsn)
	if err != nil {
		return errors.New("WAITLIST_DATABASE_URL illisible")
	}
	cfg.MaxConns = 1
	pool, err := pgxpool.NewWithConfig(ctx, cfg)
	if err != nil {
		return errors.New("connexion a la base impossible")
	}
	defer pool.Close()
	return fn(ctx, pool)
}
