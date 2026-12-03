package seedcontent

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

var now = time.Date(2026, 12, 3, 12, 0, 0, 0, time.UTC)

const head = "texte,lat,lng,type,langue,accroche,scheduled_at,hashtags\n"

func TestParseValid(t *testing.T) {
	in := head +
		`"Bonjour, Namur !",50.45935,4.86265,standard,fr,,,"namur, #Citadelle,namur"` + "\n" +
		`"Énigme + réponse",50.45952,4.86229,mystery,fr,"Une drôle de cheminée ?",,namur` + "\n" +
		`Capsule,50.45907,4.86091,capsule,nl,,2027-06-30T00:00:00+02:00,` + "\n"
	rows, warns, errs := Parse(strings.NewReader(in), now)
	if len(errs) != 0 || len(warns) != 0 {
		t.Fatalf("erreurs %v, avertissements %v", errs, warns)
	}
	if len(rows) != 3 {
		t.Fatalf("%d lignes, attendu 3", len(rows))
	}
	if got := strings.Join(rows[0].Hashtags, " "); got != "namur citadelle" {
		t.Errorf("hashtags = %q", got)
	}
	if rows[0].Line != 2 || rows[2].Line != 4 {
		t.Errorf("numeros de ligne %d, %d", rows[0].Line, rows[2].Line)
	}
	if rows[1].Teaser != "Une drôle de cheminée ?" || rows[1].Type != "mystery" {
		t.Errorf("mystere mal lu : %+v", rows[1])
	}
	if rows[2].ScheduledAt == nil || rows[2].ScheduledAt.UTC().Format(time.RFC3339) != "2027-06-29T22:00:00Z" {
		t.Errorf("scheduled_at = %v", rows[2].ScheduledAt)
	}
}

func TestParseErrors(t *testing.T) {
	cases := map[string]string{
		"texte vide":        `,50.4,4.8,standard,fr,,,`,
		"trop long":         `"` + strings.Repeat("é", 251) + `",50.4,4.8,standard,fr,,,`,
		"lat invalide":      `x,abc,4.8,standard,fr,,,`,
		"hors de Belgique":  `x,4.8,50.4,standard,fr,,,`,
		"NaN":               `x,NaN,NaN,standard,fr,,,`,
		"accroche UTF-8":    "x,50.4,4.8,mystery,fr,\xff,,",
		"type inconnu":      `x,50.4,4.8,boost,fr,,,`,
		"langue inconnue":   `x,50.4,4.8,standard,de,,,`,
		"accroche reservee": `x,50.4,4.8,standard,fr,teaser,,`,
		"accroche longue":   `x,50.4,4.8,mystery,fr,` + strings.Repeat("a", 121) + `,,`,
		"capsule sans date": `x,50.4,4.8,capsule,fr,,,`,
		"date reservee":     `x,50.4,4.8,standard,fr,,2027-01-01T00:00:00+01:00,`,
		"date sans fuseau":  `x,50.4,4.8,capsule,fr,,2027-01-01T00:00:00,`,
		"hashtag accent":    `x,50.4,4.8,standard,fr,,,liège`,
		"colonnes":          `x,50.4,4.8,standard`,
	}
	for name, line := range cases {
		rows, _, errs := Parse(strings.NewReader(head+line+"\n"), now)
		if len(errs) != 1 || len(rows) != 0 {
			t.Errorf("%s : %d erreur(s) %v, %d ligne(s)", name, len(errs), errs, len(rows))
			continue
		}
		if errs[0].Line != 2 {
			t.Errorf("%s : erreur ligne %d, attendu 2", name, errs[0].Line)
		}
	}
}

func TestParseKeepsGoingAndReportsEveryBadLine(t *testing.T) {
	in := head + "x,50.4,4.8,standard,fr,,,\n" + "y,50.4,4.8,nope,fr,,,\n" + "z,50.4,4.8,standard,de,,,\n"
	rows, _, errs := Parse(strings.NewReader(in), now)
	if len(rows) != 1 || len(errs) != 2 || errs[0].Line != 3 || errs[1].Line != 4 {
		t.Fatalf("lignes %d, erreurs %v", len(rows), errs)
	}
}

func TestParsePastCapsuleIsSkipped(t *testing.T) {
	in := head + "x,50.4,4.8,capsule,fr,,2026-06-30T00:00:00+02:00,\n"
	rows, warns, errs := Parse(strings.NewReader(in), now)
	if len(rows) != 0 || len(errs) != 0 || len(warns) != 1 {
		t.Fatalf("lignes %d, avertissements %v, erreurs %v", len(rows), warns, errs)
	}
}

func TestParseDuplicate(t *testing.T) {
	in := head + "x,50.4,4.8,standard,fr,,,\n" + "x,50.40000,4.80000,standard,fr,,,a\n"
	_, _, errs := Parse(strings.NewReader(in), now)
	if len(errs) != 1 || !strings.Contains(errs[0].Msg, "ligne 2") {
		t.Fatalf("erreurs %v", errs)
	}
}

func TestParseBadHeader(t *testing.T) {
	_, _, errs := Parse(strings.NewReader("text,lat,lng,type,langue,accroche,scheduled_at,hashtags\n"), now)
	if len(errs) != 1 || errs[0].Line != 1 {
		t.Fatalf("erreurs %v", errs)
	}
	// A spreadsheet's BOM is accepted.
	if _, _, errs := Parse(strings.NewReader("\ufeff"+head), now); len(errs) != 0 {
		t.Fatalf("BOM refuse : %v", errs)
	}
}

// The starter-content files in the repository, when present, must import
// without error (PR #51 adds them).
func TestRepositoryFiles(t *testing.T) {
	files, _ := filepath.Glob("../../../docs/marketing/contenu-depart/*.csv")
	if len(files) == 0 {
		t.Skip("pas de fichier de contenu de depart")
	}
	for _, f := range files {
		fh, err := os.Open(f)
		if err != nil {
			t.Fatal(err)
		}
		rows, _, errs := Parse(fh, now)
		fh.Close()
		if len(errs) > 0 {
			t.Errorf("%s : %v", filepath.Base(f), errs)
		}
		if len(rows) == 0 {
			t.Errorf("%s : aucun message", filepath.Base(f))
		}
	}
}
