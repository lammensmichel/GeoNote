package site

import (
	"bytes"
	"embed"
	"fmt"
	"html/template"
	"strings"
)

// Textes legaux du site. privacy.*.md et terms.*.md sont des copies exactes
// de mobile/assets/legal (meme version que l'appli, verifie par legal_test.go) ;
// waitlist.*.md est propre au site (liste d'attente) et s'ajoute a la fin de
// la politique de confidentialite.
//
//go:embed legal/*.md
var legalFS embed.FS

// LegalDoc : une page legale du site, servie a /{lang}/{Slug}.
type LegalDoc struct {
	Slug string // chemin, identique dans les trois langues
	File string // prefixe du fichier dans legal/
}

var (
	PrivacyDoc = LegalDoc{Slug: "confidentialite", File: "privacy"}
	TermsDoc   = LegalDoc{Slug: "conditions", File: "terms"}
	LegalDocs  = []LegalDoc{PrivacyDoc, TermsDoc}
)

// legalLabels : textes de la page autour du texte legal.
var legalLabels = map[string]struct {
	LangNav, Home, Privacy, Terms, Contact, Made string
}{
	"fr": {"Langue", "Accueil", "Politique de confidentialité", "Conditions d'utilisation", "Contact :", "GeoNote — fait en Belgique."},
	"nl": {"Taal", "Home", "Privacybeleid", "Gebruiksvoorwaarden", "Contact:", "GeoNote — gemaakt in België."},
	"en": {"Language", "Home", "Privacy policy", "Terms of use", "Contact:", "GeoNote — made in Belgium."},
}

var legalTmpl = template.Must(template.New("legal").Parse(`<!doctype html>
<html lang="{{.Lang}}">
  <head>
    <meta charset="utf-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title>{{.Title}} — GeoNote</title>
    <meta name="theme-color" content="#f2542d">
{{- range .Alternates}}
    <link rel="alternate" hreflang="{{.Lang}}" href="{{.Href}}">
{{- end}}
    <link rel="icon" type="image/svg+xml" href="/assets/logo.svg">
    <link rel="stylesheet" href="/assets/site.css">
  </head>
  <body>
    <div class="wrap">
      <header class="top">
        <a class="brand" href="/{{.Lang}}/"><img src="/assets/logo.svg" alt="" width="36" height="36">GeoNote</a>
        <nav class="lang" aria-label="{{.L.LangNav}}">
{{- range .Alternates}}
        <a href="{{.Href}}" hreflang="{{.Lang}}" lang="{{.Lang}}"{{if .Current}} aria-current="page"{{end}}>{{.Label}}</a>
{{- end}}
        </nav>
      </header>

      <main class="legal">
{{.Body}}
      </main>

      <footer>
        <ul>
          <li><a href="/{{.Lang}}/">{{.L.Home}}</a></li>
          <li><a href="/{{.Lang}}/confidentialite">{{.L.Privacy}}</a></li>
          <li><a href="/{{.Lang}}/conditions">{{.L.Terms}}</a></li>
        </ul>
        <p>{{.L.Contact}} <a href="mailto:geonote.belgique@gmail.com">geonote.belgique@gmail.com</a></p>
        <p>{{.L.Made}}</p>
      </footer>
    </div>
  </body>
</html>
`))

type alternate struct {
	Lang, Href, Label string
	Current           bool
}

// renderLegal construit la page HTML d'un texte legal dans une langue.
func renderLegal(doc LegalDoc, lang string) ([]byte, error) {
	src, err := legalFS.ReadFile("legal/" + doc.File + "." + lang + ".md")
	if err != nil {
		return nil, err
	}
	md := string(src)
	if doc == PrivacyDoc {
		extra, err := legalFS.ReadFile("legal/waitlist." + lang + ".md")
		if err != nil {
			return nil, err
		}
		md = strings.TrimRight(md, "\n") + "\n\n" + string(extra)
	}
	body, title := markdownToHTML(md)
	if title == "" {
		return nil, fmt.Errorf("%s.%s.md : titre « # » manquant", doc.File, lang)
	}
	labels, ok := legalLabels[lang]
	if !ok {
		return nil, fmt.Errorf("langue %q sans libelles", lang)
	}
	var alts []alternate
	for _, l := range Langs {
		alts = append(alts, alternate{Lang: l, Href: "/" + l + "/" + doc.Slug, Label: strings.ToUpper(l), Current: l == lang})
	}
	var buf bytes.Buffer
	err = legalTmpl.Execute(&buf, map[string]any{
		"Lang": lang, "Title": title, "Alternates": alts, "L": labels,
		"Body": template.HTML(body), // deja echappe par markdownToHTML
	})
	return buf.Bytes(), err
}

// markdownToHTML convertit le Markdown simple des textes legaux (« # »,
// « ## », listes « - », paragraphes ; voir docs/legal/README.md) en HTML.
// Tout le texte est echappe : aucune balise du fichier ne passe telle quelle.
// Renvoie aussi le titre « # ».
func markdownToHTML(md string) (string, string) {
	var out strings.Builder
	var title string
	var para []string
	inList := false
	flushPara := func() {
		if len(para) > 0 {
			out.WriteString("<p>" + template.HTMLEscapeString(strings.Join(para, " ")) + "</p>\n")
			para = nil
		}
	}
	closeList := func() {
		if inList {
			out.WriteString("</ul>\n")
			inList = false
		}
	}
	for _, raw := range strings.Split(strings.ReplaceAll(md, "\r\n", "\n"), "\n") {
		line := strings.TrimSpace(raw)
		switch {
		case line == "":
			flushPara()
			closeList()
		case strings.HasPrefix(line, "# "):
			flushPara()
			closeList()
			title = strings.TrimSpace(line[2:])
			out.WriteString("<h1>" + template.HTMLEscapeString(title) + "</h1>\n")
		case strings.HasPrefix(line, "## "):
			flushPara()
			closeList()
			out.WriteString("<h2>" + template.HTMLEscapeString(strings.TrimSpace(line[3:])) + "</h2>\n")
		case strings.HasPrefix(line, "- "):
			flushPara()
			if !inList {
				out.WriteString("<ul>\n")
				inList = true
			}
			out.WriteString("<li>" + template.HTMLEscapeString(strings.TrimSpace(line[2:])) + "</li>\n")
		default:
			closeList()
			para = append(para, line)
		}
	}
	flushPara()
	closeList()
	return out.String(), title
}
