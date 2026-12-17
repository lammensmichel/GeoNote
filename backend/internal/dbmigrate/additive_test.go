package dbmigrate

import (
	"errors"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"testing"

	"github.com/mimi6060/GeoNote/backend/migrations"
)

// Racine du depot, depuis backend/internal/dbmigrate.
func repoRoot(t *testing.T) string {
	t.Helper()
	_, here, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("chemin du test introuvable")
	}
	return filepath.Join(filepath.Dir(here), "..", "..", "..")
}

func sqlFiles(t *testing.T, dir string) []string {
	t.Helper()
	files, err := filepath.Glob(filepath.Join(dir, "*.sql"))
	if err != nil || len(files) == 0 {
		t.Fatalf("aucun fichier dans %s (%v)", dir, err)
	}
	return files
}

// Memes cas que scripts/check-additive_test.sh.
func TestCheckAdditiveScriptCases(t *testing.T) {
	root := repoRoot(t)
	for _, f := range sqlFiles(t, filepath.Join(root, "scripts", "testdata", "additive", "ok")) {
		b, _ := os.ReadFile(f)
		if r := CheckAdditive(b); len(r) > 0 {
			t.Errorf("%s : refusee a tort (%v)", filepath.Base(f), r)
		}
	}
	for _, f := range sqlFiles(t, filepath.Join(root, "scripts", "testdata", "additive", "refused")) {
		b, _ := os.ReadFile(f)
		if r := CheckAdditive(b); len(r) == 0 {
			t.Errorf("%s : acceptee a tort", filepath.Base(f))
		}
	}
}

// Les migrations qui attendent la production (011 et suivantes) sont
// additives : la voie de secours peut les appliquer. 001 et 003 (UPDATE dans
// un declencheur) sont refusees, comme par le script : deja en production.
func TestCheckAdditiveMergedMigrations(t *testing.T) {
	files, err := load(migrations.Files)
	if err != nil {
		t.Fatal(err)
	}
	if len(files) < 14 {
		t.Fatalf("seulement %d migrations embarquees", len(files))
	}
	for _, f := range files {
		r := CheckAdditive(f.sql)
		switch {
		case f.version >= "011" && len(r) > 0:
			t.Errorf("%s : refusee (%v)", f.version, r)
		case (f.version == "001_init_schema" || f.version == "003_viral_features") && len(r) == 0:
			t.Errorf("%s : acceptee, le script la refuse", f.version)
		}
	}
}

// Cas en plus des fichiers du script, ecrits ici.
var inlineCases = []struct {
	name string
	sql  string
	ok   bool
}{
	{"create table", "CREATE TABLE t (id INT, type TEXT);", true},
	{"fk cascade", "CREATE TABLE t (u UUID REFERENCES users(id) ON DELETE CASCADE ON UPDATE CASCADE);", true},
	{"trigger", "CREATE TRIGGER x AFTER INSERT OR DELETE ON t FOR EACH ROW EXECUTE FUNCTION f();", true},
	{"drop index", "DROP INDEX IF EXISTS idx_a;", true},
	{"drop not null", "ALTER TABLE t ALTER COLUMN c DROP NOT NULL;", true},
	{"check type", "ALTER TABLE t ADD CONSTRAINT c CHECK (type IN ('a','b'));", true},
	{"add column type", "ALTER TABLE t ADD COLUMN IF NOT EXISTS type TEXT;", true},
	{"function body", "CREATE OR REPLACE FUNCTION f() RETURNS INT AS $$ SELECT 1 $$ LANGUAGE sql;", true},
	{"delete", "delete from users;", false},
	{"update in function", "CREATE FUNCTION f() RETURNS void AS $$ UPDATE t SET a = 1 $$ LANGUAGE sql;", false},
	{"truncate in string", "SELECT 'TRUNCATE users';", false},
	{"drop table", "DROP TABLE users;", false},
	{"drop column", "ALTER TABLE t DROP COLUMN c;", false},
	{"alter type", "ALTER TABLE t ALTER COLUMN c TYPE BIGINT;", false},
	{"commit", "CREATE TABLE a (id INT); COMMIT;", false},
	{"begin", "BEGIN; CREATE TABLE a (id INT);", false},
	{"backslash", "\\set x 1", false},
	{"dollar tag", "SELECT $body$ x $body$;", false},
	{"glued dollar", "SELECT a$$ x $$;", false},
	{"unterminated string", "SELECT 'abc;", false},
	{"unterminated comment", "/* abc", false},
	{"cascade drop", "ALTER TABLE t ADD CONSTRAINT c CHECK (true); DROP VIEW v CASCADE;", false},
	{"rename", "ALTER TABLE t RENAME TO u;", false},
	{"dynamic", "DO $$ BEGIN EXECUTE 'SELECT 1'; END $$;", false},
	{"bom begin", "\xEF\xBB\xBFBEGIN; CREATE TABLE a (id INT);", false},
	{"comment hides nothing", "-- DELETE\nCREATE TABLE a (id INT);", true},
	{"crlf comment", "-- x\rDELETE FROM t;", false},
	{"string continuation", "CREATE FUNCTION w() RETURNS void LANGUAGE sql AS 'DEL'\n'ETE FROM v';", false},
	{"string continuation crlf", "SELECT 'TRUNC'\r\n  'ATE';", false},
	{"string continuation comment", "SELECT 'a' -- c\n'b';", false},
	{"strings in a list", "INSERT INTO t VALUES ('a',\n'b');", true},
	{"strings in two statements", "COMMENT ON TABLE t IS 'a';\n\nCOMMENT ON TABLE u IS 'b';", true},
	{"string then dollar body", "SELECT 'a'\n$$ x $$;", true},
}

func TestCheckAdditiveRefusesNul(t *testing.T) {
	if r := CheckAdditive([]byte("CREATE TABLE a (id INT);\x00")); len(r) == 0 {
		t.Fatal("octet nul accepte")
	}
}

func TestCheckAdditiveInline(t *testing.T) {
	for _, c := range inlineCases {
		r := CheckAdditive([]byte(c.sql))
		if (len(r) == 0) != c.ok {
			t.Errorf("%s : additive=%v, attendu %v (%v)", c.name, len(r) == 0, c.ok, r)
		}
	}
}

// Le script et le Go donnent le meme verdict sur chaque cas (quand bash
// est la, comme en CI).
func TestCheckAdditiveMatchesScript(t *testing.T) {
	root := repoRoot(t)
	script := filepath.Join(root, "scripts", "check-additive.sh")
	if _, err := exec.LookPath("bash"); err != nil {
		t.Skip("bash absent")
	}
	if _, err := os.Stat(script); err != nil {
		t.Skip("script absent")
	}
	files := append(sqlFiles(t, filepath.Join(root, "scripts", "testdata", "additive", "ok")),
		sqlFiles(t, filepath.Join(root, "scripts", "testdata", "additive", "refused"))...)
	files = append(files, sqlFiles(t, filepath.Join(root, "backend", "migrations"))...)
	dir := t.TempDir()
	for i, c := range inlineCases {
		f := filepath.Join(dir, filepath.Base(t.Name())+"_"+string(rune('a'+i))+".sql")
		if err := os.WriteFile(f, []byte(c.sql), 0o600); err != nil {
			t.Fatal(err)
		}
		files = append(files, f)
	}
	for _, f := range files {
		err := exec.Command("bash", script, f).Run()
		code := 0
		var exitErr *exec.ExitError
		if errors.As(err, &exitErr) {
			code = exitErr.ExitCode()
		} else if err != nil {
			t.Fatalf("%s : %v", f, err)
		}
		if code != 0 && code != 10 {
			t.Fatalf("%s : code %d du script", filepath.Base(f), code)
		}
		b, _ := os.ReadFile(f)
		goOK := len(CheckAdditive(b)) == 0
		if goOK != (code == 0) {
			t.Errorf("%s : script additive=%v, Go additive=%v", filepath.Base(f), code == 0, goOK)
		}
	}
}
