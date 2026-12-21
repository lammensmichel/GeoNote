package model

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// The legal texts shown in the app carry the same version as the one stored
// with each consent; a text change without a TermsVersion change shows here.
func TestLegalTextsMatchTermsVersion(t *testing.T) {
	dir := filepath.Join("..", "..", "..", "mobile", "assets", "legal")
	files, err := filepath.Glob(filepath.Join(dir, "*.md"))
	if err != nil {
		t.Fatal(err)
	}
	if len(files) != 6 {
		t.Fatalf("want 6 legal texts in %s, got %d", dir, len(files))
	}
	for _, f := range files {
		b, err := os.ReadFile(f)
		if err != nil {
			t.Fatal(err)
		}
		lines := strings.SplitN(string(b), "\n", 4)
		if len(lines) < 3 || !strings.Contains(lines[2], " "+TermsVersion+" ") {
			t.Errorf("%s: version line must contain %q", filepath.Base(f), TermsVersion)
		}
		if strings.ContainsAny(string(b), "[]") {
			t.Errorf("%s: placeholder in square brackets left", filepath.Base(f))
		}
	}
}
