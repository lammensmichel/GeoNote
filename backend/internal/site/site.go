// Package site sert la page d'accueil publique de GeoNote (FR/NL/EN) depuis
// l'API elle-meme : meme adresse que /api/v1/waitlist, donc aucun reglage
// CORS. Les fichiers sont statiques (static/) et peuvent aussi etre heberges
// ailleurs tels quels en changeant la balise <meta name="geonote-api">.
package site

import (
	"embed"
	"io/fs"
	"mime"
	"net/http"
	"path"
	"strconv"
	"strings"
)

//go:embed static
var embedded embed.FS

// Langs : langues du site, la premiere est la langue par defaut.
var Langs = []string{"fr", "nl", "en"}

// csp : le site n'utilise que ses propres fichiers (pas de script en ligne,
// pas de police ni de traceur externe) et n'appelle que l'API de la meme origine.
const csp = "default-src 'none'; script-src 'self'; style-src 'self'; img-src 'self'; " +
	"connect-src 'self'; form-action 'self'; base-uri 'none'; frame-ancestors 'none'"

// cacheControl : court, pour qu'une correction de texte arrive vite.
const cacheControl = "public, max-age=300"

// Register declare les routes du site aupres du routeur (a brancher en GET
// et en HEAD) :
// / (redirection selon la langue du navigateur), /fr, /fr/ (idem nl, en),
// /fr/confidentialite et /fr/conditions (idem nl, en) et /assets/*.
// Le paquet reste sans dependance au routeur.
func Register(get func(pattern string, h http.HandlerFunc)) {
	static, err := fs.Sub(embedded, "static")
	if err != nil {
		panic(err) // impossible : le dossier est embarque a la compilation
	}
	get("/", redirectToLang)
	for _, lang := range Langs {
		page := lang + "/index.html"
		get("/"+lang, http.RedirectHandler("/"+lang+"/", http.StatusMovedPermanently).ServeHTTP)
		get("/"+lang+"/", func(w http.ResponseWriter, r *http.Request) {
			serveFile(w, static, page)
		})
		for _, doc := range LegalDocs {
			html, err := renderLegal(doc, lang)
			if err != nil {
				panic(err) // textes embarques : couvert par legal_test.go
			}
			get("/"+lang+"/"+doc.Slug, func(w http.ResponseWriter, r *http.Request) {
				serveBytes(w, "text/html; charset=utf-8", html)
			})
		}
	}
	get("/assets/*", func(w http.ResponseWriter, r *http.Request) {
		name := strings.TrimPrefix(r.URL.Path, "/assets/")
		if name == "" || strings.Contains(name, "/") || !fs.ValidPath(name) {
			http.NotFound(w, r)
			return
		}
		serveFile(w, static, "assets/"+name)
	})
}

func redirectToLang(w http.ResponseWriter, r *http.Request) {
	w.Header().Set("Vary", "Accept-Language")
	w.Header().Set("Cache-Control", "no-cache")
	http.Redirect(w, r, "/"+PreferredLang(r.Header.Get("Accept-Language"))+"/", http.StatusFound)
}

// PreferredLang choisit fr, nl ou en d'apres l'en-tete Accept-Language
// (« nl-BE,nl;q=0.9,fr;q=0.8 » -> nl). A egalite, l'ordre de l'en-tete
// l'emporte ; rien de connu -> fr.
func PreferredLang(header string) string {
	best, bestQ := Langs[0], 0.0
	for _, part := range strings.Split(header, ",") {
		fields := strings.Split(part, ";")
		tag := strings.ToLower(strings.TrimSpace(fields[0]))
		if i := strings.IndexByte(tag, '-'); i >= 0 {
			tag = tag[:i]
		}
		q := 1.0
		for _, p := range fields[1:] {
			p = strings.TrimSpace(p)
			if v, ok := strings.CutPrefix(p, "q="); ok {
				if f, err := strconv.ParseFloat(v, 64); err == nil {
					q = min(f, 1)
				}
			}
		}
		if q > bestQ && known(tag) {
			best, bestQ = tag, q
		}
	}
	return best
}

func known(lang string) bool {
	for _, l := range Langs {
		if l == lang {
			return true
		}
	}
	return false
}

func serveFile(w http.ResponseWriter, static fs.FS, name string) {
	data, err := fs.ReadFile(static, name)
	if err != nil {
		http.Error(w, "404 page not found", http.StatusNotFound)
		return
	}
	ctype := mime.TypeByExtension(path.Ext(name))
	if ctype == "" {
		ctype = "application/octet-stream"
	}
	serveBytes(w, ctype, data)
}

func serveBytes(w http.ResponseWriter, ctype string, data []byte) {
	h := w.Header()
	h.Set("Content-Type", ctype)
	// Remplace la CSP « API JSON » de middleware.SecurityHeaders.
	h.Set("Content-Security-Policy", csp)
	h.Set("Cache-Control", cacheControl)
	_, _ = w.Write(data)
}
