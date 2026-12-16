package seedcontent

import (
	"bytes"
	"strings"
	"testing"
	"time"
)

func TestMigrationSQL(t *testing.T) {
	sched := time.Date(2027, 6, 30, 0, 0, 0, 0, time.FixedZone("", 2*3600))
	files := []File{{Name: "namur.csv", Rows: []Row{
		{Line: 2, Content: "L'eau d'ici ; -- pas un commentaire /* non plus */", Lat: 50.45935, Lng: 4.86265, Type: "standard", Hashtags: []string{"namur", "citadelle"}},
		{Line: 3, Content: "Réponse", Lat: 50.45952, Lng: 4.86229, Type: "mystery", Teaser: "Une drôle d'énigme ?"},
		{Line: 4, Content: "Capsule", Lat: 50.45907, Lng: 4.86091, Type: "capsule", ScheduledAt: &sched},
	}}}
	out, err := MigrationSQL("GeoNote", files)
	if err != nil {
		t.Fatal(err)
	}
	sql := string(out)
	for _, want := range []string{
		"SELECT 'GeoNote', 'officiel@geonote.invalid', '', 'official'",
		"WHERE NOT EXISTS (SELECT 1 FROM users WHERE role = 'official')\nON CONFLICT DO NOTHING;",
		"'L''eau d''ici ; -- pas un commentaire /* non plus */'::text",
		"ST_MakePoint(4.86265, 50.45935)",
		"ARRAY['namur', 'citadelle']::text[]",
		"'Une drôle d''énigme ?'::text",
		"'2027-06-30T00:00:00+02:00'::timestamptz",
		"ARRAY[]::text[], 'capsule'::text",
		"namur.csv (3) ; total 3 message(s).",
	} {
		if !strings.Contains(sql, want) {
			t.Errorf("absent : %q", want)
		}
	}
	if n := strings.Count(sql, "INSERT INTO messages"); n != 3 {
		t.Errorf("%d INSERT de messages, attendu 3", n)
	}
	if n := strings.Count(sql, "NULL, 50, v.sched"); n != 3 {
		t.Errorf("expires_at NULL / rayon 50 : %d fois, attendu 3", n)
	}
	for _, bad := range []string{"\\", "$", "UPDATE", "DELETE", "DROP"} {
		if strings.Contains(sql, bad) {
			t.Errorf("la migration contient %q", bad)
		}
	}
	again, _ := MigrationSQL("GeoNote", files)
	if !bytes.Equal(out, again) {
		t.Error("deux generations donnent des fichiers differents")
	}
}

func TestMigrationSQLRefuses(t *testing.T) {
	ok := Row{Line: 2, Content: "ok", Lat: 50.5, Lng: 4.5, Type: "standard"}
	cases := map[string]struct {
		author string
		row    Row
	}{
		"auteur vide":     {"", ok},
		"auteur injecte":  {"GeoNote'--", ok},
		"antislash":       {"GeoNote", Row{Line: 2, Content: `a\b`, Type: "standard"}},
		"dollar":          {"GeoNote", Row{Line: 2, Content: "5 $ le cafe", Type: "standard"}},
		"accroche dollar": {"GeoNote", Row{Line: 2, Content: "a", Type: "mystery", Teaser: "$$"}},
		"octet nul":       {"GeoNote", Row{Line: 2, Content: "a\x00", Type: "standard"}},
		"type inconnu":    {"GeoNote", Row{Line: 2, Content: "a", Type: "x'); --"}},
	}
	for name, c := range cases {
		if _, err := MigrationSQL(c.author, []File{{Name: "a.csv", Rows: []Row{c.row}}}); err == nil {
			t.Errorf("%s : accepte", name)
		}
	}
}
