package dbmigrate

import (
	"bytes"
	"regexp"
	"strings"
)

// CheckAdditive applique a une migration les memes regles que
// scripts/check-additive.sh : elle ne doit ni supprimer ni reecrire de
// donnees. Renvoie la liste des raisons du refus (vide = additive).
//
// C'est une traduction ligne a ligne du script (meme lecture des chaines,
// commentaires et corps $$, memes mots refuses). Les deux sont testes sur
// les memes fichiers (scripts/testdata/additive) ; si l'un change, l'autre
// doit suivre. En cas de doute, refuser.
func CheckAdditive(sql []byte) []string {
	var reasons []string
	// Octet nul : PostgreSQL le refuse, et bash le retire (le script ne
	// voit donc pas la meme chose) ; refuser.
	if bytes.IndexByte(sql, 0) >= 0 {
		reasons = append(reasons, "octet nul")
	}
	if bytes.IndexByte(sql, '\\') >= 0 {
		reasons = append(reasons, "antislash (meta-commande psql ou chaine E'')")
	}
	if hasDollarTag(sql) {
		reasons = append(reasons, "guillemets dollar nommes ($tag$)")
	}
	text := stripAllowed(normalize(sql))
	for _, word := range refusedWords {
		if strings.Contains(text, " "+word+" ") {
			reasons = append(reasons, word)
		}
	}
	if altersType(text) {
		reasons = append(reasons, "ALTER TABLE ... TYPE")
	}
	return reasons
}

var refusedWords = []string{
	"DELETE", "TRUNCATE", "UPDATE", "DROP", "CASCADE", "RENAME", "RULE", "EXECUTE",
	"DROPGEOMETRYCOLUMN", "DROPGEOMETRYTABLE", "UPDATEGEOMETRYSRID", "LO_UNLINK",
	"SET SCHEMA", "SET UNLOGGED", "COMMIT", "ROLLBACK", "ABORT",
	"__TRANSACTION__", "__UNTERMINATED__", "__GLUED_DOLLAR__",
	"__STRING_CONTINUATION__",
}

// Classes de caracteres de la locale C (octet par octet), comme le script.
func isPunct(c byte) bool {
	return (c >= '!' && c <= '/') || (c >= ':' && c <= '@') || (c >= '[' && c <= '`') || (c >= '{' && c <= '~')
}

func isSpace(c byte) bool {
	return c == ' ' || (c >= '\t' && c <= '\r')
}

func isPrint(c byte) bool { return c >= ' ' && c <= '~' }

// Octet permis dans un tag $tag$ : lettre, chiffre, _ ou octet non ASCII
// (ni imprimable ni espace en locale C).
func isTagByte(c byte, first bool) bool {
	switch {
	case c == '_', (c >= 'A' && c <= 'Z'), (c >= 'a' && c <= 'z'):
		return true
	case !first && c >= '0' && c <= '9':
		return true
	}
	return !isPrint(c) && !isSpace(c)
}

// hasDollarTag : grep -aE '\$([A-Za-z_]|[^[:print:][:space:]])(...)*\$'.
func hasDollarTag(b []byte) bool {
	for i := 0; i < len(b); i++ {
		if b[i] != '$' || i+1 >= len(b) || !isTagByte(b[i+1], true) {
			continue
		}
		j := i + 2
		for j < len(b) && isTagByte(b[j], false) {
			j++
		}
		if j < len(b) && b[j] == '$' {
			return true
		}
	}
	return false
}

func upperASCII(b []byte) []byte {
	out := make([]byte, len(b))
	for i, c := range b {
		if c >= 'a' && c <= 'z' {
			c -= 'a' - 'A'
		}
		out[i] = c
	}
	return out
}

var transactionStart = regexp.MustCompile(`^[\t\n\v\f\r ]*(BEGIN|START|END|PREPARE)([\t\n\v\f\r ]|$)`)

// normalize reprend la fonction normalize() du script (awk puis tr/sed) :
// texte sans commentaires, guillemets remplaces par des espaces (contenu
// garde), majuscules, une seule ligne, chaque signe entoure d'espaces.
func normalize(src []byte) string {
	src = bytes.TrimPrefix(src, []byte("\xEF\xBB\xBF"))
	// awk lit des lignes et remet "\n" apres chacune, meme la derniere.
	buf := src
	if len(buf) > 0 && buf[len(buf)-1] != '\n' {
		buf = append(append([]byte{}, buf...), '\n')
	}

	var out, top, bad bytes.Buffer
	const (
		code = iota
		str
		lineComment
		blockComment
		ident
	)
	st, body, depth := code, false, 0
	// cont : 1 juste apres une chaine '...', 2 si un retour a la ligne a
	// suivi (une nouvelle chaine serait collee a la premiere).
	cont := 0
	var prev byte
	hasPrev := false

	emit := func(c byte) {
		if c == ';' && (st == str || st == ident) {
			c = '?'
		}
		var piece []byte
		if isPunct(c) && c != '_' && c != '$' {
			piece = []byte{' ', c, ' '}
		} else {
			piece = []byte{c}
		}
		out.Write(piece)
		if !body && st == code {
			top.Write(piece)
		}
	}

	n := len(buf)
	for i := 0; i < n; i++ {
		c := buf[i]
		two := i+1 < n && c == buf[i+1]
		if c == '$' && two && (body || st == code) {
			if !body && hasPrev && ((!isPunct(prev) && !isSpace(prev)) || prev == '_' || prev == '$') {
				bad.WriteString(" __GLUED_DOLLAR__ ")
			}
			body = !body
			st, depth = code, 0
			i++
			out.WriteByte(' ')
			hasPrev = false
			cont = 0
			continue
		}
		var next byte
		if i+1 < n {
			next = buf[i+1]
		}
		switch st {
		case code:
			if cont > 0 {
				switch {
				case c == '\n' || c == '\r':
					cont = 2
				case c == '\'':
					if cont == 2 {
						bad.WriteString(" __STRING_CONTINUATION__ ")
					}
					cont = 0
				case c != ' ' && c != '\t' && c != '\f' && c != '\v' &&
					!(c == '-' && next == '-') && !(c == '/' && next == '*'):
					cont = 0
				}
			}
			prev, hasPrev = c, true
			switch {
			case c == '-' && next == '-':
				st = lineComment
				i++
				out.WriteByte(' ')
				top.WriteByte(' ')
			case c == '/' && next == '*':
				st, depth = blockComment, 1
				i++
				out.WriteByte(' ')
				top.WriteByte(' ')
			case c == '\'':
				st = str
				out.WriteByte(' ')
			case c == '"':
				st = ident
				out.WriteByte(' ')
			default:
				emit(c)
			}
		case str, ident:
			q := byte('\'')
			if st == ident {
				q = '"'
			}
			switch {
			case c == q && next == q:
				i++
				out.WriteByte(' ')
			case c == q:
				st = code
				out.WriteByte(' ')
				if q == '\'' {
					cont = 1
				}
			default:
				emit(c)
			}
		case lineComment:
			if c == '\n' || c == '\r' {
				st = code
				hasPrev = false
				if cont > 0 {
					cont = 2
				}
			}
		case blockComment:
			switch {
			case cont > 0 && (c == '\n' || c == '\r'):
				cont = 2
			case c == '/' && next == '*':
				depth++
				i++
			case c == '*' && next == '/':
				i++
				depth--
				if depth == 0 {
					st = code
					hasPrev = false
				}
			}
		}
	}

	for _, stmt := range bytes.Split(upperASCII(top.Bytes()), []byte(";")) {
		if transactionStart.Match(stmt) {
			bad.WriteString(" __TRANSACTION__ ")
		}
	}
	if body || st == str || st == blockComment || st == ident {
		bad.WriteString(" __UNTERMINATED__ ")
	}

	// print out bad (+ "\n") | tr '\n\r\t\f\v' ' ' | tr a-z A-Z | tr -s ' '
	// | sed 's/^/ /; s/$/ /'
	raw := append(out.Bytes(), bad.Bytes()...)
	raw = append(raw, '\n')
	var sq bytes.Buffer
	sq.WriteByte(' ')
	lastSpace := false
	for _, c := range upperASCII(raw) {
		if c == '\n' || c == '\r' || c == '\t' || c == '\f' || c == '\v' {
			c = ' '
		}
		if c == ' ' && lastSpace {
			continue
		}
		lastSpace = c == ' '
		sq.WriteByte(c)
	}
	sq.WriteByte(' ')
	return sq.String()
}

// Formes sans risque retirees avant la recherche des mots interdits
// (strip_allowed_once du script). CompilePOSIX : meme choix de
// correspondance (la plus longue) que sed -E.
var allowedForms = []struct {
	re   *regexp.Regexp
	repl string
}{
	{regexp.MustCompilePOSIX(` ON (DELETE|UPDATE) (CASCADE|RESTRICT|NO ACTION|SET NULL|SET DEFAULT) `), ` _fk_ `},
	{regexp.MustCompilePOSIX(` (BEFORE|AFTER|INSTEAD OF) (INSERT|UPDATE|DELETE|TRUNCATE)( OF [^ ]+( , [^ ]+)*)?( OR (INSERT|UPDATE|DELETE|TRUNCATE)( OF [^ ]+( , [^ ]+)*)?)* `), ` _trg_ `},
	{regexp.MustCompilePOSIX(` EXECUTE (FUNCTION|PROCEDURE) `), ` _trg_exec_ `},
	{regexp.MustCompilePOSIX(` DROP (FUNCTION|CONSTRAINT|INDEX|TRIGGER|POLICY|VIEW) (_|[^[:punct:][:space:]])`), ` _drop_ok_ ${2}`},
	{regexp.MustCompilePOSIX(` ALTER (COLUMN )?([^ ;,()]+) DROP (DEFAULT|NOT NULL) `), ` ALTER ${1}${2} _drop_ok_ `},
}

// stripAllowed : deux passes, comme le script (deux formes collees
// partagent un espace).
func stripAllowed(text string) string {
	for pass := 0; pass < 2; pass++ {
		for _, f := range allowedForms {
			text = f.re.ReplaceAllString(text, f.repl)
		}
	}
	return text
}

var (
	typeColumn   = regexp.MustCompilePOSIX(` ADD COLUMN (IF NOT EXISTS )?TYPE `)
	typeInParen  = regexp.MustCompilePOSIX(` \( TYPE `)
	alterTypeRef = regexp.MustCompilePOSIX(` ALTER TABLE .* TYPE( |$)`)
)

// altersType : TYPE dans un ALTER TABLE, instruction par instruction ; une
// colonne nommee « type » est acceptee.
func altersType(text string) bool {
	for _, stmt := range strings.Split(text, ";") {
		stmt = typeColumn.ReplaceAllString(stmt, " _col_ ")
		stmt = typeInParen.ReplaceAllString(stmt, " ( _col_ ")
		if alterTypeRef.MatchString(stmt) {
			return true
		}
	}
	return false
}
