package dbmigrate

import (
	"errors"
	"testing"
	"testing/fstest"
)

func TestLoadSkipsSeedAndSorts(t *testing.T) {
	fsys := fstest.MapFS{
		"002_seed_data.up.sql": {Data: []byte("INSERT INTO users VALUES (1);")},
		"003_b.up.sql":         {Data: []byte("CREATE TABLE b (id INT);")},
		"001_a.up.sql":         {Data: []byte("CREATE TABLE a (id INT);")},
		"001_a.down.sql":       {Data: []byte("DROP TABLE a;")},
	}
	files, err := load(fsys)
	if err != nil {
		t.Fatal(err)
	}
	if len(files) != 2 || files[0].version != "001_a" || files[1].version != "003_b" {
		t.Fatalf("files = %+v", files)
	}
}

func TestLoadRefusesBadFiles(t *testing.T) {
	cases := map[string]string{
		"1_short.up.sql":        "CREATE TABLE a (id INT);",
		"004_Upper.up.sql":      "CREATE TABLE a (id INT);",
		"004_begin.up.sql":      "begin;\nCREATE TABLE a (id INT);",
		"004_commit.up.sql":     "CREATE TABLE a (id INT);\n  COMMIT ;",
		"004_concurrent.up.sql": "CREATE INDEX CONCURRENTLY i ON a (id);",
		"004_start.up.sql":      "START   TRANSACTION;",
	}
	for name, sql := range cases {
		_, err := load(fstest.MapFS{name: {Data: []byte(sql)}})
		if !errors.Is(err, ErrBadFile) {
			t.Errorf("%s : err = %v, attendu ErrBadFile", name, err)
		}
	}
}

func TestPending(t *testing.T) {
	files := []file{
		{"001_a", []byte("CREATE TABLE a (id INT);")},
		{"002_b", []byte("CREATE TABLE b (id INT);")},
		{"003_c", []byte("CREATE TABLE c (id INT);")},
	}

	todo, _, err := pending(files, state{applied: map[string]bool{}})
	if err != nil || len(todo) != 3 {
		t.Fatalf("base vide : %d, %v", len(todo), err)
	}

	// Trou au milieu : 002 manque, 001 et 003 sont faites.
	todo, _, err = pending(files, state{hasTable: true, hasUsers: true,
		applied: map[string]bool{"001_a": true, "003_c": true}})
	if err != nil || len(todo) != 1 || todo[0].version != "002_b" {
		t.Fatalf("trou : %+v, %v", todo, err)
	}

	_, _, err = pending(files, state{hasUsers: true, applied: map[string]bool{}})
	if !errors.Is(err, ErrNeedsBaseline) {
		t.Fatalf("tables sans migration enregistree : err = %v", err)
	}

	bad := append(files, file{"004_d", []byte("DELETE FROM a;")})
	todo, refused, err := pending(bad, state{applied: map[string]bool{}})
	if !errors.Is(err, ErrNotAdditive) || todo != nil || len(refused["004_d"]) == 0 || len(refused) != 1 {
		t.Fatalf("non additive : todo=%v refused=%v err=%v", todo, refused, err)
	}

	// Une migration non additive deja appliquee ne bloque rien.
	todo, _, err = pending(bad, state{hasTable: true, hasUsers: true,
		applied: map[string]bool{"001_a": true, "004_d": true}})
	if err != nil || len(todo) != 2 {
		t.Fatalf("deja appliquee : %d, %v", len(todo), err)
	}
}
