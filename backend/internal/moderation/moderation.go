// Package moderation refuses, before publishing, the notes and comments that
// break GeoNote's rules (#88): insults, threats or hate (FR/NL/EN word list in
// words.go), and phone numbers or e-mail addresses in what everyone can read.
//
// The check is pure (no database, no network) and costs some tens of microseconds
// for a 500-character note. The answer never says which word matched (the
// list is in this public repository anyway: the point is not to teach the
// author how to get around it in the moment).
package moderation

import (
	"regexp"
	"strings"
	"unicode"
)

// Reason says why a text is refused. Empty = allowed.
type Reason string

const (
	// Allowed: nothing found.
	Allowed Reason = ""
	// Blocked: an insult, a threat or a hateful expression (words.go).
	Blocked Reason = "blocked"
	// Contact: a phone number or an e-mail address.
	Contact Reason = "contact"
)

// Check looks at text. checkContact also refuses phone numbers and e-mail
// addresses (public notes and comments: anyone can read them).
func Check(text string, checkContact bool) Reason {
	if containsBlocked(text) {
		return Blocked
	}
	if checkContact && (containsEmail(text) || containsPhone(text)) {
		return Contact
	}
	return Allowed
}

// --- word list ---------------------------------------------------------------

var (
	blockedWords   map[string]struct{}            // one normalized word
	blockedPhrases []string                       // several normalized words, " w1 w2 " form
	threatPhrases  []string                       // " w1 w2 " form, allowed when a game follows
	gameStarts     map[string]struct{}            // normalized prepositions before a game
	gameSkips      map[string]struct{}            // normalized articles between it and the game
	threatStill    map[string]struct{}            // normalized words that keep a game threat refused
	games          [][]string                     // normalized games, as word sequences
	shippingSet    map[string]struct{}            // one-word markers that make « fdp » mean shipping costs
	shippingPhrase []string                       // several-word markers, " w1 w2 " form
	unlessOf       [][]string                     // normalized expressions refused unless « de » + a harmless word follow
	ofHarmless     map[string]struct{}            // harmless words after « de »
	notGame        map[string]map[string]struct{} // game word → next words that mean it is not the game
)

func wordSet(list []string) map[string]struct{} {
	m := make(map[string]struct{})
	for _, e := range list {
		for _, w := range tokens(e) {
			m[w] = struct{}{}
		}
	}
	return m
}

func init() {
	blockedWords = make(map[string]struct{})
	for _, list := range [][]string{blockedFR, blockedNL, blockedEN} {
		for _, entry := range list {
			words := tokens(entry)
			switch len(words) {
			case 0:
			case 1:
				blockedWords[words[0]] = struct{}{}
			default:
				blockedPhrases = append(blockedPhrases, " "+strings.Join(words, " ")+" ")
			}
		}
	}
	for _, list := range [][]string{threatFR, threatNL, threatEN} {
		for _, entry := range list {
			if words := tokens(entry); len(words) > 0 {
				threatPhrases = append(threatPhrases, " "+strings.Join(words, " ")+" ")
			}
		}
	}
	shippingSet = make(map[string]struct{})
	for _, e := range shippingWords {
		switch words := tokens(e); len(words) {
		case 0:
		case 1:
			shippingSet[words[0]] = struct{}{}
		default:
			shippingPhrase = append(shippingPhrase, " "+strings.Join(words, " ")+" ")
		}
	}
	ofHarmless = wordSet(ofHarmlessWords)
	notGame = make(map[string]map[string]struct{})
	for g, next := range notGameBefore {
		notGame[tokens(g)[0]] = wordSet(next)
	}
	for _, e := range unlessOfWords {
		if words := tokens(e); len(words) > 0 {
			unlessOf = append(unlessOf, words)
		}
	}
	gameStarts = wordSet(gamePrepositions)
	threatStill = wordSet(threatStillWords)
	gameSkips = wordSet(gameArticles)
	for _, g := range gameWords {
		if words := tokens(g); len(words) > 0 {
			games = append(games, words)
		}
	}
}

func containsBlocked(text string) bool {
	all := tokens(text)
	for _, w := range all {
		if _, ok := blockedWords[w]; ok {
			return true
		}
	}
	// A game excuses a threat only if nothing in the whole note (before or
	// after it, in any sentence part) speaks of a weapon, a place or « then ».
	stillInNote := false
	for _, w := range all {
		if _, ok := threatStill[w]; ok {
			stillInNote = true
			break
		}
	}
	// Expressions are looked for inside one sentence part only, so that
	// « mon jean est sale, noir de boue » does not read « sale noir ».
	for _, part := range clauses(text) {
		words := tokens(part)
		if len(words) == 0 {
			continue
		}
		if hasWord(words, shippingWord) && !isShipping(part, words) {
			return true // « fdp », « dégage fdp »; not « fdp offerts dès 30 € »
		}
		if len(words) < 2 {
			continue
		}
		joined := " " + strings.Join(words, " ") + " "
		for _, p := range blockedPhrases {
			if strings.Contains(joined, p) {
				return true
			}
		}
		for _, e := range unlessOf {
			if containsUnlessOf(words, e) {
				return true
			}
		}
		for _, p := range threatPhrases {
			if containsThreat(joined, p, stillInNote) {
				return true
			}
		}
	}
	return false
}

func hasWord(words []string, w string) bool {
	for _, x := range words {
		if x == w {
			return true
		}
	}
	return false
}

// isShipping: the sentence part speaks of shipping costs or a price, so
// « fdp » there means « frais de port ».
func isShipping(part string, words []string) bool {
	hasDigit := strings.ContainsAny(part, "0123456789")
	if hasDigit && strings.ContainsRune(part, '€') {
		return true // a price: « 5 € »
	}
	for _, w := range words {
		if _, ok := shippingSet[w]; ok {
			if _, price := priceWords[w]; price && !hasDigit {
				continue // « euros » without an amount is not a price
			}
			return true
		}
	}
	joined := " " + strings.Join(words, " ") + " "
	for _, p := range shippingPhrase {
		if strings.Contains(joined, p) {
			return true
		}
	}
	return false
}

// containsUnlessOf says whether expression e occurs in words at least once
// not followed by « de » (or « d' ») and a word of ofHarmlessWords (« sale
// noir de boue » passes; « sale noir », « sale noir de ta race » do not).
func containsUnlessOf(words, e []string) bool {
	for i := 0; i+len(e) <= len(words); i++ {
		match := true
		for k := range e {
			if words[i+k] != e[k] {
				match = false
				break
			}
		}
		if !match {
			continue
		}
		j := i + len(e)
		if j+1 < len(words) && (words[j] == "de" || words[j] == "d") {
			if _, harmless := ofHarmless[words[j+1]]; harmless {
				continue // « … de boue »: about a thing, not a person
			}
		}
		return true
	}
	return false
}

// containsThreat says whether threat p occurs in joined (both in " w1 w2 "
// form) at least once without a game right after it. A game does not excuse
// the threat when stillInNote (a word of threatStillWords anywhere in the
// note: « je sais où tu habites, je vais te tuer au foot »).
func containsThreat(joined, p string, stillInNote bool) bool {
	for from := 0; ; {
		i := strings.Index(joined[from:], p)
		if i < 0 {
			return false
		}
		end := from + i + len(p) // just after the trailing space of p
		if stillInNote || !gameFollows(strings.Fields(joined[end:])) {
			return true
		}
		from = end - 1 // keep the space: the next match may start there
	}
}

// gameFollows: words start with a preposition, maybe articles (2 at most), then
// a game: « à FIFA », « au ping pong », « aux échecs », « at chess ».
func gameFollows(words []string) bool {
	if len(words) == 0 {
		return false
	}
	if _, ok := gameStarts[words[0]]; !ok {
		return false
	}
	words = words[1:]
	for n := 0; n < 2 && len(words) > 0; n++ {
		if _, ok := gameSkips[words[0]]; !ok {
			break
		}
		if isGameAt(words) {
			return true // « de » can also start a game: « dames »… keep simple
		}
		words = words[1:]
	}
	return isGameAt(words)
}

func isGameAt(words []string) bool {
	for _, g := range games {
		if len(words) < len(g) {
			continue
		}
		match := true
		for k := range g {
			if words[k] != g[k] {
				match = false
				break
			}
		}
		if match {
			if len(g) == 1 && len(words) > 1 {
				if _, no := notGame[g[0]][words[1]]; no {
					continue // « at the foot of your bed »
				}
			}
			return true
		}
	}
	return false
}

// clauses splits text into sentence parts at isClauseBreak, except a « , » or
// « . » between two digits (a price « 4,90 € », « 1.5 km »).
func clauses(text string) []string {
	rs := []rune(text)
	var out []string
	from := 0
	for i, r := range rs {
		if !isClauseBreak(r) {
			continue
		}
		if (r == ',' || r == '.') && i > 0 && i+1 < len(rs) && isDigit(rs[i-1]) && isDigit(rs[i+1]) {
			continue
		}
		if i > from {
			out = append(out, string(rs[from:i]))
		}
		from = i + 1
	}
	if from < len(rs) {
		out = append(out, string(rs[from:]))
	}
	return out
}

func isClauseBreak(r rune) bool {
	switch r {
	case '.', ',', ';', ':', '!', '?', '\n', '\r', '…':
		return true
	}
	return false
}

// tokens lowercases text, removes accents, undoes the common digit/symbol
// swaps (c0nnard, $alope), turns a letter stretched 3 times or more back into
// one (connaaaard = connard; a double letter like « nn » stays) and splits on
// everything that is not a letter. Apostrophes split too: « t'es » gives
// « t », « es ».
func tokens(text string) []string {
	var out []string
	var word []rune
	flush := func() {
		if len(word) > 0 {
			out = append(out, string(squeeze(word)))
			word = word[:0]
		}
	}
	for _, r := range strings.ToLower(text) {
		r = fold(r)
		if !unicode.IsLetter(r) {
			flush()
			continue
		}
		word = append(word, r)
	}
	flush()
	return out
}

// squeeze replaces each run of 3 or more identical letters by one letter.
func squeeze(w []rune) []rune {
	out := make([]rune, 0, len(w))
	for i := 0; i < len(w); {
		j := i
		for j < len(w) && w[j] == w[i] {
			j++
		}
		if j-i >= 3 {
			out = append(out, w[i])
		} else {
			out = append(out, w[i:j]...)
		}
		i = j
	}
	return out
}

// fold maps an accented letter to its base letter and a look-alike symbol to
// the letter it hides. Other runes are returned unchanged.
func fold(r rune) rune {
	switch r {
	case 'à', 'á', 'â', 'ä', 'ã', 'å', '@', '4':
		return 'a'
	case 'ç':
		return 'c'
	case 'é', 'è', 'ê', 'ë', '3':
		return 'e'
	case 'î', 'ï', 'í', 'ì', '1':
		return 'i'
	case 'ô', 'ö', 'ó', 'ò', 'õ', '0':
		return 'o'
	case 'û', 'ü', 'ú', 'ù':
		return 'u'
	case 'ÿ', 'ý':
		return 'y'
	case 'ñ':
		return 'n'
	case '$', '5':
		return 's'
	case '7':
		return 't'
	}
	return r
}

// --- contact details ---------------------------------------------------------

// Plain address, or one written « nom (at) site.be » / « nom [at] site.be ».
var emailRe = regexp.MustCompile(`(?i)[a-z0-9._%+\-]+(?:@|\s*\(at\)\s*|\s*\[at\]\s*)[a-z0-9\-]+(?:\.[a-z0-9\-]+)*\.[a-z]{2,}`)

func containsEmail(text string) bool {
	if !strings.Contains(text, "@") && !strings.Contains(strings.ToLower(text), "at)") && !strings.Contains(strings.ToLower(text), "at]") {
		return false // skip the regexp for the usual text
	}
	return emailRe.MatchString(text)
}

// containsPhone finds a phone number: a first group of at least 2 digits
// starting with 0 (or right after « + »), then groups of at least 2 digits,
// with, at the end of one of the groups, 9 or 10 digits in all after « 0 »,
// 11 to 15 after « 00 » and 9 to 15 after « + » (longest number in the
// world: 15 digits). Longer runs of digits (an order or parcel reference
// « 0123456789012 », « 000123456789 ») and a number glued to « BE » (VAT
// « BE0123456789 ») are not phone numbers; « gsm0470123456 » still is. Groups are separated by spaces or by one of . - / (with
// spaces around it or not); « (0) » as in « +32 (0)470 » is ignored.
// Belgian numbers have 9 (02 123 45 67) or 10 (0470 12 34 56) digits and are
// written 0470/12.34.56 or 02/123.45.67: the punctuation may change once.
// Once punctuation is used, a plain space ends the number, so dates
// (01/02/2026 03/02/2026), hours (08.30-12.00 13.00-17.00), scores (0-1 2-0)
// and prices (0.50 0.80) do not match.
func containsPhone(text string) bool {
	rs := []rune(strings.ReplaceAll(text, "(0)", " "))
	n := len(rs)
	digitsAt := func(j int) int { // length of the digit run starting at j
		k := j
		for k < n && isDigit(rs[k]) {
			k++
		}
		return k - j
	}
	for i := 0; i < n; i++ {
		start := i
		if rs[i] == '+' {
			start = i + 1
		} else if rs[i] != '0' {
			continue
		}
		if i > 0 && (isDigit(rs[i-1]) || rs[i-1] == '+') {
			continue // not the beginning of a number
		}
		if afterVATPrefix(rs, i) {
			continue // « BE0123456789 »: a company number, not a phone
		}
		first := digitsAt(start)
		if first < 2 {
			continue
		}
		minDigits, maxDigits := 9, 15 // after « + »
		if rs[i] == '0' {
			minDigits, maxDigits = 9, 10
			if rs[i+1] == '0' { // « 00 » international prefix
				if first >= 3 && rs[i+2] == '0' {
					continue // « 000… »: no country code starts with 0
				}
				minDigits, maxDigits = 11, 15
			}
		}
		digits := first
		if digits >= minDigits && digits <= maxDigits {
			return true
		}
		j := start + first
		var punct rune // last punctuation separator used, 0 = none yet
		changes := 0
		for digits < maxDigits && j < n {
			// separator: spaces, at most one punctuation mark, spaces
			k := j
			for k < n && isSpace(rs[k]) {
				k++
			}
			var p rune
			if k < n && (rs[k] == '.' || rs[k] == '-' || rs[k] == '/') {
				p = rs[k]
				k++
				for k < n && isSpace(rs[k]) {
					k++
				}
			}
			if k == j {
				break // no separator
			}
			if p == 0 && punct != 0 {
				break // a plain space after punctuation: end of the number
			}
			if p != 0 {
				if punct != 0 && p != punct {
					changes++
					if changes > 1 {
						break
					}
				}
				punct = p
			}
			g := digitsAt(k)
			if g < 2 {
				break
			}
			digits += g
			j = k + g
			if digits >= minDigits && digits <= maxDigits {
				return true
			}
		}
	}
	return false
}

// afterVATPrefix: rs[i] comes right after the 2 letters « BE » (any case),
// themselves not glued to another letter and written right after « TVA »,
// « BTW », « VAT » or « n° d'entreprise / ondernemingsnr » (maybe « n° »),
// and starts a VAT number: 10 digits glued (« BE0123456789 ») or written
// 0123.456.789, not followed by more digits. « BE0470.12.34.56 » and
// « appelle-moi BE0470123456 » stay phone numbers.
func afterVATPrefix(rs []rune, i int) bool {
	if i < 2 || unicode.ToLower(rs[i-2]) != 'b' || unicode.ToLower(rs[i-1]) != 'e' {
		return false
	}
	if i > 2 && unicode.IsLetter(rs[i-3]) {
		return false
	}
	if !afterVATWord(rs[max(0, i-2-vatLookBack) : i-2]) {
		return false
	}
	k := i
	for _, size := range []int{4, 3, 3} {
		if k > i && k < len(rs) && rs[k] == '.' {
			k++
		}
		for n := 0; n < size; n++ {
			if k >= len(rs) || !isDigit(rs[k]) {
				return false
			}
			k++
		}
	}
	// then the end of the number: no more digits, even after a separator
	if k < len(rs) && isDigit(rs[k]) {
		return false
	}
	for k < len(rs) && (isSpace(rs[k]) || rs[k] == '.' || rs[k] == '-' || rs[k] == '/') {
		k++
	}
	return k >= len(rs) || !isDigit(rs[k])
}

var priceWords = map[string]struct{}{"eur": {}, "euro": {}, "euros": {}}

// Words that announce a VAT or company number, and the « n° » that may follow.
var (
	vatWords   = map[string]struct{}{"tva": {}, "btw": {}, "vat": {}, "entreprise": {}, "ondernemingsnr": {}, "ondernemingsnummer": {}}
	vatNumbers = map[string]struct{}{"n": {}, "no": {}, "nr": {}, "num": {}, "numero": {}, "nummer": {}}
)

const vatLookBack = 40 // runes read before « BE »

// afterVATWord: before ends with a word of vatWords, maybe followed by « n° »,
// with only spaces or punctuation after it (« TVA: », « N° d'entreprise »,
// « BTW nr. »).
func afterVATWord(before []rune) bool {
	if len(before) > 0 && unicode.IsDigit(before[len(before)-1]) {
		return false
	}
	words := tokens(string(before))
	if n := len(words); n > 1 {
		if _, ok := vatNumbers[words[n-1]]; ok {
			words = words[:n-1]
		}
	}
	if len(words) == 0 {
		return false
	}
	last := words[len(words)-1]
	if _, ok := vatWords[last]; !ok {
		return false
	}
	if last != "entreprise" {
		return true
	}
	// « entreprise » alone is not enough: « n° d'entreprise », « numéro d'entreprise »
	if n := len(words); n >= 2 {
		prev := words[n-2]
		if _, ok := vatNumbers[prev]; ok {
			return true
		}
		if prev == "d" && n >= 3 {
			_, ok := vatNumbers[words[n-3]]
			return ok
		}
	}
	return false
}

func isDigit(r rune) bool { return r >= '0' && r <= '9' }

func isSpace(r rune) bool { return r == ' ' || r == '\u00a0' || r == '\t' }
