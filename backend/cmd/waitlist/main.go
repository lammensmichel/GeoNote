// Command waitlist prepares the launch e-mail to the site's waiting list and
// erases the list once it is sent (ticket #109, promise of the site's privacy
// text: one e-mail, with a one-click unsubscribe link, then the list is erased).
//
//	go run ./cmd/waitlist links -base https://geo-note-pi.vercel.app > liens.csv
//	go run ./cmd/waitlist count
//	go run ./cmd/waitlist purge          # asks first; -yes skips the question
//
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
  go run ./cmd/waitlist purge [-yes]                   efface toute la liste (apres l'e-mail de lancement)`

func main() {
	if len(os.Args) < 2 {
		fmt.Fprintln(os.Stderr, usage)
		os.Exit(2)
	}
	cmd, args := os.Args[1], os.Args[2:]
	fs := flag.NewFlagSet(cmd, flag.ExitOnError)
	base := fs.String("base", "", "adresse de l'API de production, ex. https://geo-note-pi.vercel.app (links)")
	yes := fs.Bool("yes", false, "ne pas poser la question avant d'effacer (purge)")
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
				if err := writeLinks(os.Stdout, *base, entries); err != nil {
					return err
				}
				fmt.Fprintf(os.Stderr, "%d lien(s) ecrit(s). Donnees personnelles : ne pas publier, effacer le fichier apres l'envoi.\n", len(entries))
				return nil
			})
		}
	case "count":
		err = withPool(func(ctx context.Context, pool *pgxpool.Pool) error {
			n, err := repository.CountWaitlist(ctx, pool)
			if err != nil {
				return errors.New("comptage impossible")
			}
			fmt.Printf("%d inscrit(s) sur la liste d'attente.\n", n)
			return nil
		})
	case "purge":
		err = withPool(func(ctx context.Context, pool *pgxpool.Pool) error {
			n, err := repository.CountWaitlist(ctx, pool)
			if err != nil {
				return errors.New("comptage impossible")
			}
			if !*yes {
				q := fmt.Sprintf("Effacer les %d inscrit(s) de la liste d'attente ? A faire seulement apres l'envoi de l'e-mail de lancement.", n)
				if err := confirm(os.Stdin, os.Stderr, q); err != nil {
					return err
				}
			}
			done, err := repository.PurgeWaitlist(ctx, pool)
			if err != nil {
				return errors.New("effacement impossible : rien n'a ete efface")
			}
			fmt.Printf("%d inscrit(s) efface(s) : la liste d'attente est vide.\n", done)
			return nil
		})
	default:
		fmt.Fprintln(os.Stderr, usage)
		os.Exit(2)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "Erreur :", err)
		os.Exit(1)
	}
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
func writeLinks(out io.Writer, base string, entries []repository.WaitlistEntry) error {
	w := csv.NewWriter(out)
	_ = w.Write([]string{"email", "locale", "unsubscribe_url"})
	for _, e := range entries {
		locale := e.Locale
		if !model.WaitlistLocales[locale] {
			locale = "fr"
		}
		_ = w.Write([]string{e.Email, locale, model.WaitlistUnsubscribeURL(base, e.ID, locale)})
	}
	w.Flush()
	return w.Error()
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
