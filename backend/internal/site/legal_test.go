package site

import (
	"bytes"
	"io/fs"
	"net/http"
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

// Les textes du site sont des copies exactes de ceux de l'appli
// (mobile/assets/legal, version verifiee par model/terms_version_test.go).
// Apres une modification dans l'appli : cp mobile/assets/legal/*.md backend/internal/site/legal/
func TestLegalTextsMatchApp(t *testing.T) {
	appDir := filepath.Join("..", "..", "..", "mobile", "assets", "legal")
	appFiles, err := filepath.Glob(filepath.Join(appDir, "*.md"))
	if err != nil || len(appFiles) != 6 {
		t.Fatalf("textes de l'appli introuvables dans %s (%v, %d fichiers)", appDir, err, len(appFiles))
	}
	for _, f := range appFiles {
		want, err := os.ReadFile(f)
		if err != nil {
			t.Fatal(err)
		}
		got, err := legalFS.ReadFile("legal/" + filepath.Base(f))
		if err != nil {
			t.Errorf("%s absent du site : %v", filepath.Base(f), err)
			continue
		}
		if !bytes.Equal(got, want) {
			t.Errorf("legal/%s differe de mobile/assets/legal (recopier le fichier)", filepath.Base(f))
		}
	}
	entries, _ := fs.Glob(legalFS, "legal/*.md")
	if len(entries) != 6+len(Langs) {
		t.Errorf("legal/ : %d fichiers, attendu 6 textes + %d waitlist.*.md", len(entries), len(Langs))
	}
}

func TestLegalPagesServed(t *testing.T) {
	h := routes(t)
	for _, lang := range Langs {
		for _, doc := range LegalDocs {
			path := "/" + lang + "/" + doc.Slug
			rec := get(t, h, path, nil)
			if rec.Code != http.StatusOK {
				t.Fatalf("%s: %d", path, rec.Code)
			}
			if ct := rec.Header().Get("Content-Type"); ct != "text/html; charset=utf-8" {
				t.Errorf("%s Content-Type %q", path, ct)
			}
			if rec.Header().Get("Content-Security-Policy") != csp {
				t.Errorf("%s CSP absente", path)
			}
			body := rec.Body.String()
			src, _ := legalFS.ReadFile("legal/" + doc.File + "." + lang + ".md")
			title := strings.TrimPrefix(strings.SplitN(string(src), "\n", 2)[0], "# ")
			for _, needle := range []string{
				`<html lang="` + lang + `">`,
				"<h1>" + escape(title) + "</h1>",
				" " + model.TermsVersion + " ", // meme version que l'appli
				`<li><a href="/` + lang + `/">`,
				`href="/` + lang + `/confidentialite"`,
				`href="/` + lang + `/conditions"`,
				`hreflang="nl" href="/nl/` + doc.Slug + `"`,
				`aria-current="page">` + strings.ToUpper(lang) + `<`,
			} {
				if !strings.Contains(body, needle) {
					t.Errorf("%s: %q manquant", path, needle)
				}
			}
			if m := externRe.FindString(body); m != "" {
				t.Errorf("%s: ressource externe %q", path, m)
			}
			if m := inlineRe.FindString(body); m != "" {
				t.Errorf("%s: code en ligne %q", path, m)
			}
			// Chaque intertitre du texte apparait dans la page.
			for _, line := range strings.Split(string(src), "\n") {
				if h2, ok := strings.CutPrefix(line, "## "); ok && !strings.Contains(body, "<h2>"+escape(h2)+"</h2>") {
					t.Errorf("%s: intertitre %q manquant", path, h2)
				}
			}
			waitlist, _ := legalFS.ReadFile("legal/waitlist." + lang + ".md")
			heading := strings.TrimPrefix(strings.SplitN(string(waitlist), "\n", 2)[0], "## ")
			hasWaitlist := strings.Contains(body, "<h2>"+escape(heading)+"</h2>")
			if hasWaitlist != (doc == PrivacyDoc) {
				t.Errorf("%s: partie liste d'attente presente = %v", path, hasWaitlist)
			}
		}
	}
}

// La partie « liste d'attente » dit bien ce que fait le code.
func TestWaitlistSectionFacts(t *testing.T) {
	for _, lang := range Langs {
		b, err := legalFS.ReadFile("legal/waitlist." + lang + ".md")
		if err != nil {
			t.Fatal(err)
		}
		s := string(b)
		if !strings.HasPrefix(s, "## ") {
			t.Errorf("waitlist.%s.md doit commencer par « ## »", lang)
		}
		// Duree de la cle IP de la limite (waitlistRate 1/30 s, burst 10 :
		// seau plein apres 300 s, +1 s ; cmd/server/limiters.go).
		if !strings.Contains(s, " 5 min") {
			t.Errorf("waitlist.%s.md : duree de la cle IP (~5 minutes) absente", lang)
		}
		if strings.ContainsAny(s, "[]*") {
			t.Errorf("waitlist.%s.md : Markdown non pris en charge ou crochet oublie", lang)
		}
	}
}

func TestMarkdownToHTML(t *testing.T) {
	html, title := markdownToHTML("# Titre <b>\n\nVersion 1.\n\n## A & B\n\nligne un\nligne deux\n- x < y\n- z\n\nfin\n")
	want := "<h1>Titre &lt;b&gt;</h1>\n<p>Version 1.</p>\n<h2>A &amp; B</h2>\n<p>ligne un ligne deux</p>\n<ul>\n<li>x &lt; y</li>\n<li>z</li>\n</ul>\n<p>fin</p>\n"
	if html != want || title != "Titre <b>" {
		t.Errorf("got %q (titre %q)\nwant %q", html, title, want)
	}
}

// Les pages d'accueil pointent vers les pages legales qui existent, aussi a
// cote de la case de consentement de la liste d'attente.
func TestHomeLinksToLegalPages(t *testing.T) {
	for _, lang := range Langs {
		p := page(t, lang)
		for _, doc := range LegalDocs {
			if !strings.Contains(p, `href="/`+lang+`/`+doc.Slug+`"`) {
				t.Errorf("%s: lien vers /%s/%s manquant", lang, lang, doc.Slug)
			}
		}
		i := strings.Index(p, `name="consent"`)
		end := strings.Index(p[max(i, 0):], "</label>")
		if i < 0 || end < 0 || !strings.Contains(p[i:i+end], `href="/`+lang+`/confidentialite"`) {
			t.Errorf("%s: lien de confidentialite absent de la case de consentement", lang)
		}
		if strings.Contains(p, "/privacy\"") || strings.Contains(p, "/terms\"") {
			t.Errorf("%s: ancien lien /privacy ou /terms", lang)
		}
	}
}

func escape(s string) string {
	var b bytes.Buffer
	for _, r := range s {
		switch r {
		case '&':
			b.WriteString("&amp;")
		case '<':
			b.WriteString("&lt;")
		case '>':
			b.WriteString("&gt;")
		case '\'':
			b.WriteString("&#39;")
		case '"':
			b.WriteString("&#34;")
		default:
			b.WriteRune(r)
		}
	}
	return b.String()
}
