package site

import (
	"io/fs"
	"net/http"
	"net/http/httptest"
	"regexp"
	"sort"
	"strings"
	"testing"
)

// routes reproduit le routage de chi pour les motifs du site : chemin exact,
// ou prefixe pour un motif termine par « * ».
func routes(t *testing.T) http.Handler {
	t.Helper()
	exact := map[string]http.HandlerFunc{}
	prefix := map[string]http.HandlerFunc{}
	Register(func(p string, h http.HandlerFunc) {
		if strings.HasSuffix(p, "*") {
			prefix[strings.TrimSuffix(p, "*")] = h
			return
		}
		if _, dup := exact[p]; dup {
			t.Fatalf("route %s declaree deux fois", p)
		}
		exact[p] = h
	})
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if h, ok := exact[r.URL.Path]; ok {
			h(w, r)
			return
		}
		for p, h := range prefix {
			if strings.HasPrefix(r.URL.Path, p) {
				h(w, r)
				return
			}
		}
		http.NotFound(w, r)
	})
}

func get(t *testing.T, h http.Handler, path string, header map[string]string) *httptest.ResponseRecorder {
	t.Helper()
	req := httptest.NewRequest(http.MethodGet, path, nil)
	for k, v := range header {
		req.Header.Set(k, v)
	}
	rec := httptest.NewRecorder()
	h.ServeHTTP(rec, req)
	return rec
}

func TestPreferredLang(t *testing.T) {
	cases := map[string]string{
		"":                             "fr",
		"de-DE,de;q=0.9":               "fr",
		"nl-BE,nl;q=0.9,fr;q=0.8":      "nl",
		"en-GB,en;q=0.9":               "en",
		"fr-BE,fr;q=0.9,en;q=0.8":      "fr",
		"de;q=1,en;q=0.5,nl;q=0.7":     "nl",
		"EN-us":                        "en",
		"nl;q=0,en":                    "en",
		"nl;q=abc":                     "nl",
		"*":                            "fr",
		"fr;q=0.5, nl;q=0.5":           "fr",
		"  en  ;  q=0.9 , fr ; q=0.95": "fr",
		"en;q=5,nl":                    "en",
	}
	for header, want := range cases {
		if got := PreferredLang(header); got != want {
			t.Errorf("PreferredLang(%q) = %q, want %q", header, got, want)
		}
	}
}

func TestRootRedirectsByLanguage(t *testing.T) {
	h := routes(t)
	for header, want := range map[string]string{"": "/fr/", "nl-BE,nl;q=0.9": "/nl/", "en": "/en/"} {
		rec := get(t, h, "/", map[string]string{"Accept-Language": header})
		if rec.Code != http.StatusFound || rec.Header().Get("Location") != want {
			t.Errorf("Accept-Language %q: %d %q, want 302 %q", header, rec.Code, rec.Header().Get("Location"), want)
		}
		if rec.Header().Get("Vary") != "Accept-Language" {
			t.Errorf("Vary manquant")
		}
	}
	rec := get(t, h, "/nl", nil)
	if rec.Code != http.StatusMovedPermanently || rec.Header().Get("Location") != "/nl/" {
		t.Errorf("/nl: %d %q", rec.Code, rec.Header().Get("Location"))
	}
}

func TestPagesServed(t *testing.T) {
	h := routes(t)
	for _, lang := range Langs {
		rec := get(t, h, "/"+lang+"/", nil)
		if rec.Code != http.StatusOK {
			t.Fatalf("/%s/: %d", lang, rec.Code)
		}
		if ct := rec.Header().Get("Content-Type"); !strings.HasPrefix(ct, "text/html") {
			t.Errorf("/%s/ Content-Type %q", lang, ct)
		}
		if rec.Header().Get("Content-Security-Policy") != csp {
			t.Errorf("/%s/ CSP absente", lang)
		}
		body := rec.Body.String()
		if !strings.Contains(body, `<html lang="`+lang+`">`) {
			t.Errorf("/%s/ mauvaise langue", lang)
		}
	}
}

func TestAssets(t *testing.T) {
	h := routes(t)
	for path, ctype := range map[string]string{
		"/assets/site.css": "text/css",
		"/assets/site.js":  "javascript",
		"/assets/logo.svg": "image/svg+xml",
	} {
		rec := get(t, h, path, nil)
		if rec.Code != http.StatusOK || !strings.Contains(rec.Header().Get("Content-Type"), ctype) {
			t.Errorf("%s: %d %q", path, rec.Code, rec.Header().Get("Content-Type"))
		}
	}
	for _, path := range []string{"/assets/", "/assets/nope.css", "/assets/../fr/index.html", "/assets/x/y.css"} {
		if rec := get(t, h, path, nil); rec.Code != http.StatusNotFound {
			t.Errorf("%s: %d, want 404", path, rec.Code)
		}
	}
}

var (
	idRe      = regexp.MustCompile(`id="([^"]+)"`)
	nameRe    = regexp.MustCompile(`name="(email|city|website|age|consent)"`)
	msgRe     = regexp.MustCompile(`data-msg-([a-z-]+)="([^"]*)"`)
	optionRe  = regexp.MustCompile(`<option value="([^"]*)">`)
	externRe  = regexp.MustCompile(`(src|href)="(https?:)?//`)
	inlineRe  = regexp.MustCompile(`<script>|<style|\sstyle="|\son[a-z]+="`)
	jsMsgKeys = regexp.MustCompile(`msg\('([a-z-]+)'\)`)
)

func page(t *testing.T, lang string) string {
	t.Helper()
	b, err := fs.ReadFile(embedded, "static/"+lang+"/index.html")
	if err != nil {
		t.Fatal(err)
	}
	return string(b)
}

func all(re *regexp.Regexp, s string, group int) []string {
	var out []string
	for _, m := range re.FindAllStringSubmatch(s, -1) {
		out = append(out, m[group])
	}
	sort.Strings(out)
	return out
}

// Les trois pages doivent rester alignees : memes champs, memes messages,
// memes villes ; et respecter la CSP (rien d'externe, rien en ligne).
func TestPagesConsistent(t *testing.T) {
	ref := page(t, Langs[0])
	js, err := fs.ReadFile(embedded, "static/assets/site.js")
	if err != nil {
		t.Fatal(err)
	}
	for _, key := range all(jsMsgKeys, string(js), 1) {
		if !strings.Contains(ref, `data-msg-`+key+`="`) {
			t.Errorf("site.js utilise le message %q absent de la page", key)
		}
	}
	for _, lang := range Langs {
		p := page(t, lang)
		for _, check := range []struct {
			re    *regexp.Regexp
			group int
		}{{idRe, 1}, {nameRe, 1}, {msgRe, 1}, {optionRe, 1}} {
			if got, want := strings.Join(all(check.re, p, check.group), ","), strings.Join(all(check.re, ref, check.group), ","); got != want {
				t.Errorf("%s: %s = %s, want %s", lang, check.re, got, want)
			}
		}
		for _, m := range msgRe.FindAllStringSubmatch(p, -1) {
			if strings.TrimSpace(m[2]) == "" {
				t.Errorf("%s: message %s vide", lang, m[1])
			}
		}
		if m := externRe.FindString(p); m != "" {
			t.Errorf("%s: ressource externe %q (bloquee par la CSP)", lang, m)
		}
		if m := inlineRe.FindString(p); m != "" {
			t.Errorf("%s: code en ligne %q (bloque par la CSP)", lang, m)
		}
		for _, needle := range []string{
			`<meta name="description"`, `<meta property="og:title"`, `<meta property="og:locale"`,
			`hreflang="x-default"`, `name="website"`, `data-msg-done="`, `{city}`,
		} {
			if !strings.Contains(p, needle) {
				t.Errorf("%s: %s manquant", lang, needle)
			}
		}
		// Sans JavaScript, un envoi natif ne doit jamais mettre l'e-mail dans l'URL.
		if !strings.Contains(p, `method="post" action="/api/v1/waitlist"`) {
			t.Errorf("%s: formulaire sans method=post vers l'API", lang)
		}
		if strings.Contains(p, " checked") {
			t.Errorf("%s: aucune case ne doit etre pre-cochee", lang)
		}
	}
}
