// Package seedcontent reads and checks the starter-content CSV files
// (docs/marketing/contenu-depart, ticket #18) posted by the official GeoNote
// account (ticket #10). It has no database code: cmd/seedcontent does the
// import.
package seedcontent

import (
	"encoding/csv"
	"errors"
	"fmt"
	"io"
	"math"
	"regexp"
	"strconv"
	"strings"
	"time"
	"unicode/utf8"
)

// Header is the expected first line of every file, in this order.
var Header = []string{"texte", "lat", "lng", "type", "langue", "accroche", "scheduled_at", "hashtags"}

// Limits, the same as the API (model.CreateMessageRequest) where one exists.
const (
	MaxContentBytes = 500
	MaxTeaserRunes  = 120
	MaxHashtags     = 10
)

// Belgium, with a margin: catches swapped or mistyped coordinates.
const (
	minLat, maxLat = 49.4, 51.6
	minLng, maxLng = 2.5, 6.5
)

var hashtagRe = regexp.MustCompile(`^[a-z0-9_]{1,50}$`)

// Row is one checked message, ready to insert.
type Row struct {
	Line        int // line in the file (1 = header)
	Content     string
	Lat, Lng    float64
	Type        string // standard, mystery or capsule
	Lang        string // fr, nl or en (checked, not stored)
	Teaser      string // mystery only, "" = none
	ScheduledAt *time.Time
	Hashtags    []string
}

// LineError is a problem on one line of a file.
type LineError struct {
	Line int
	Msg  string
}

func (e LineError) Error() string { return fmt.Sprintf("ligne %d : %s", e.Line, e.Msg) }

// Parse reads a whole file. now decides which capsules are already past:
// those are left out with a warning (they would be revealed at once).
// Any other problem is an error, and then nothing from the file should be
// imported: errs lists every bad line, not only the first.
func Parse(r io.Reader, now time.Time) (rows []Row, warnings []LineError, errs []LineError) {
	cr := csv.NewReader(r)
	cr.FieldsPerRecord = len(Header)
	header, err := cr.Read()
	if err != nil {
		return nil, nil, []LineError{{1, "en-tete illisible : " + err.Error()}}
	}
	if len(header) > 0 {
		header[0] = strings.TrimPrefix(header[0], "\ufeff") // BOM from spreadsheets
	}
	for i, h := range Header {
		if strings.TrimSpace(header[i]) != h {
			return nil, nil, []LineError{{1, fmt.Sprintf("en-tete attendu : %s", strings.Join(Header, ","))}}
		}
	}

	seen := map[string]int{}
	for {
		rec, err := cr.Read()
		if errors.Is(err, io.EOF) {
			break
		}
		if err != nil {
			var pe *csv.ParseError
			if !errors.As(err, &pe) {
				errs = append(errs, LineError{0, err.Error()})
				break
			}
			if pe.Err != csv.ErrFieldCount {
				errs = append(errs, LineError{pe.StartLine, pe.Err.Error()})
				break // broken quoting: what follows cannot be trusted
			}
			errs = append(errs, LineError{pe.StartLine, fmt.Sprintf("%d colonnes attendues", len(Header))})
			continue
		}
		line, _ := cr.FieldPos(0)
		row, warn, err := parseRecord(rec, line, now)
		if err != nil {
			errs = append(errs, LineError{line, err.Error()})
			continue
		}
		if warn != "" {
			warnings = append(warnings, LineError{line, warn})
			continue
		}
		key := DedupKey(row)
		if first, ok := seen[key]; ok {
			errs = append(errs, LineError{line, fmt.Sprintf("doublon de la ligne %d", first)})
			continue
		}
		seen[key] = line
		rows = append(rows, row)
	}
	return rows, warnings, errs
}

// DedupKey identifies a message: same text at the same point (5 decimals,
// about 1 m). The import skips rows already in the database with this key,
// so running it twice adds nothing.
func DedupKey(r Row) string {
	return fmt.Sprintf("%.5f|%.5f|%s", r.Lat, r.Lng, r.Content)
}

func parseRecord(rec []string, line int, now time.Time) (Row, string, error) {
	row := Row{Line: line}
	for i := range rec {
		rec[i] = strings.TrimSpace(rec[i])
	}
	content, latS, lngS, typ, lang, teaser, sched, tags := rec[0], rec[1], rec[2], rec[3], rec[4], rec[5], rec[6], rec[7]

	if content == "" {
		return row, "", errors.New("texte vide")
	}
	if !utf8.ValidString(content) {
		return row, "", errors.New("texte : UTF-8 invalide")
	}
	if len(content) > MaxContentBytes {
		return row, "", fmt.Errorf("texte trop long (%d octets, max %d)", len(content), MaxContentBytes)
	}
	row.Content = content

	var err error
	if row.Lat, err = strconv.ParseFloat(latS, 64); err != nil {
		return row, "", fmt.Errorf("lat invalide : %q", latS)
	}
	if row.Lng, err = strconv.ParseFloat(lngS, 64); err != nil {
		return row, "", fmt.Errorf("lng invalide : %q", lngS)
	}
	// Written so that NaN (every comparison false) is refused too.
	if !(row.Lat >= minLat && row.Lat <= maxLat && row.Lng >= minLng && row.Lng <= maxLng) || math.IsInf(row.Lat, 0) {
		return row, "", fmt.Errorf("position %.5f,%.5f hors de Belgique (lat et lng inversees ?)", row.Lat, row.Lng)
	}

	switch typ {
	case "standard", "mystery", "capsule":
		row.Type = typ
	default:
		return row, "", fmt.Errorf("type inconnu : %q (standard, mystery ou capsule)", typ)
	}
	switch lang {
	case "fr", "nl", "en":
		row.Lang = lang
	default:
		return row, "", fmt.Errorf("langue inconnue : %q (fr, nl ou en)", lang)
	}

	if teaser != "" {
		if typ != "mystery" {
			return row, "", errors.New("accroche reservee aux messages mystere")
		}
		if !utf8.ValidString(teaser) {
			return row, "", errors.New("accroche : UTF-8 invalide")
		}
		if n := utf8.RuneCountInString(teaser); n > MaxTeaserRunes {
			return row, "", fmt.Errorf("accroche trop longue (%d caracteres, max %d)", n, MaxTeaserRunes)
		}
		row.Teaser = teaser
	}

	switch {
	case typ == "capsule" && sched == "":
		return row, "", errors.New("capsule sans scheduled_at")
	case typ != "capsule" && sched != "":
		return row, "", errors.New("scheduled_at reserve aux capsules")
	case sched != "":
		t, err := time.Parse(time.RFC3339, sched)
		if err != nil {
			return row, "", fmt.Errorf("scheduled_at invalide : %q (ISO 8601 avec fuseau, ex. 2027-06-30T00:00:00+02:00)", sched)
		}
		if !t.After(now) {
			return row, fmt.Sprintf("capsule du %s deja passee : ignoree", t.Format("2006-01-02")), nil
		}
		row.ScheduledAt = &t
	}

	if tags != "" {
		seen := map[string]bool{}
		for _, t := range strings.Split(tags, ",") {
			t = strings.ToLower(strings.TrimPrefix(strings.TrimSpace(t), "#"))
			if t == "" || seen[t] {
				continue
			}
			if !hashtagRe.MatchString(t) {
				return row, "", fmt.Errorf("hashtag invalide : %q (lettres sans accent, chiffres, _)", t)
			}
			seen[t] = true
			row.Hashtags = append(row.Hashtags, t)
		}
		if len(row.Hashtags) > MaxHashtags {
			return row, "", fmt.Errorf("trop de hashtags (%d, max %d)", len(row.Hashtags), MaxHashtags)
		}
	}
	return row, "", nil
}
