package moderation

// Blocked words and expressions, FR / NL / EN (#88): insults, threats and
// hate. To add one, write it as people type it, one entry per line, in the
// right language list: case, accents, apostrophes and punctuation do not
// matter (« Je vais te tuer ! » = « je vais te tuer »). An entry of one word
// blocks that exact word only (« connard », not « connardise »); an entry of
// several words blocks that sequence of words.
//
// Before adding a word, check that it is not also an everyday word in one of
// the three languages (FR « retard », « bamboula », « bâtard » a bread,
// NL « kanker » cancer, « geen flikker », EN « fag » a cigarette, « life's a
// bitch »): a false refusal annoys more than a missed insult, which
// can still be reported. Never add the name of a real person.
// Test cases: moderation_test.go.
//
// Threats to kill go into the threat* lists, not the blocked* ones: there
// « je vais te tuer à FIFA » or « I'll kill you at chess » is allowed, because
// the threat is followed by « à / au / aux / en / at / in / met / bij … », maybe
// an article, then a game or a sport from gameWords. « Je vais te tuer à la
// sortie » stays refused (« sortie » is not a game).

var blockedFR = []string{
	// insultes
	"connard", "connards", "connasse", "connasses", "conasse",
	"salope", "salopes", "salaud", "salauds", "pute", "putes",
	"enculé", "enculés", "enculée",
	// « fdp » is refused too, except next to « offert / inclus / gratuit /
	// frais de port » or a price in its sentence part (see shippingWords);
	// these expressions stay refused even there
	"fils de pute", "sale fdp", "espèce de fdp", "gros fdp", "bande de fdp", "t es un fdp",
	"qu un fdp", "ta gueule fdp", "fdp va", "va fdp", "tu es un fdp", "tes un fdp",
	"fdp de merde", "kys fdp", "fdp kys", "ntm fdp",
	"nique ta mère", "nique ta race",
	"trou du cul", "sous merde",
	// haine
	"pédé", "pédés", "gouine", "gouines", "bougnoule", "bougnoules",
	"bicot", "youpin", "youpins", "négro", "négros", "chintok",
	// « sale noir » and « sale race »: see unlessOfWords
	"sale nègre", "sale arabe", "sale arabes", "sale juif", "sale juive",
	"sale pd", "sale musulman", "sale gitan", "sale bicot",
	"mort aux juifs", "mort aux arabes", "mort aux noirs", "mort aux musulmans",
	"heil hitler", "sieg heil",
	// incitation au suicide
	"suicide toi", "va te suicider", "va te pendre", "tue toi",
}

var blockedNL = []string{
	// beledigingen
	"klootzak", "klootzakken", "kutwijf", "hoer", "hoeren", "slet", "sletten",
	"kankerlijer", "kankerhoer", "kankerjood", "tyfuslijer", "teringlijer", "teringhoer",
	// haat
	"kutmarokkaan", "kutmarokkanen", "vuile flikker", "neger", "negers",
	"nikker", "nikkers", "poepchinees", "makak", "makakken",
	"vuile jood", "vuile joden", "vuile neger", "vuile marokkaan", "vuile turk",
	"vuile moslim", "vuile homo",
	"dood aan de joden", "dood aan de moslims",
	// aanzetten tot zelfmoord
	"pleeg zelfmoord", "hang jezelf op",
}

var blockedEN = []string{
	// insults
	"motherfucker", "motherfuckers", "cunt", "cunts",
	"whore", "whores", "slut", "sluts", "son of a bitch",
	// hate
	"faggot", "faggots", "nigger", "niggers", "nigga", "niggas",
	"kike", "kikes", "wetback", "tranny", "trannies",
	"white power", "gas the jews", "death to jews", "death to muslims",
	// incitement to suicide
	"kill yourself", "kys",
}

// « fdp » (FR shorthand for « frais de port », shipping costs) is the one
// insult with a harmless use: it passes only when its sentence part also has
// one of these words (or « frais de port ») or a price (€, « eur », « euros »): « fdp offerts dès
// 30 € ». Not for « pute », « salaud » or « kys » (directeur, 31/12).
const shippingWord = "fdp"

var shippingWords = []string{
	"offert", "offerts", "offerte", "offertes", "inclus", "incluse", "incluses",
	"gratuit", "gratuits", "gratuite", "gratuites", "frais de port",
	"eur", "euro", "euros",
}

// Expressions refused unless « de » (or « d' ») and a harmless word of their
// own list follow them: « un pull sale noir de boue » or « sale race de
// moustiques » pass; « sale noir », « sale noir de ta race », « sale race de
// con », « sale race de boue » do not. Anything not in the short lists stays
// refused, and so does the note if a word of ofStillWords (or a blocked word)
// is in the same sentence part (« sale noir de boue de merde »).
var unlessOfWords = map[string][]string{
	"sale noir": ofMatterWords, "sale noire": ofMatterWords, "sale noirs": ofMatterWords,
	"sale noires": ofMatterWords, "sales noirs": ofMatterWords, "sales noires": ofMatterWords,
	"sale race": ofInsectWords,
}

// Dirt that makes a thing black. No « suie », « encre », « cambouis »,
// « charbon »: the same racist image as a colour.
var ofMatterWords = []string{"boue", "poussière", "terre", "peinture", "huile", "graisse"}

// Insects only: animals used to dehumanize people (rats, souris, pigeons,
// cafards, vermine, tiques, punaises…) are left out on purpose.
var ofInsectWords = []string{
	"moustiques", "moustique", "guêpes", "guêpe", "fourmis", "fourmi", "mouches", "moucherons", "frelons",
}

// Anywhere else in the same sentence part, these words turn the expression
// back into an insult aimed at someone (« t'es qu'un sale noir de boue »).
// No « ta », « tes », « vous », « ton »: « tes chaussures sales noires de boue »
// is an everyday sentence (« ta race », « ta mère » are caught by their noun).
var ofStillWords = []string{
	"merde", "race", "mère", "con", "conne", "cons", "connes", "pd", "gueule", "toi", "te", "tu",
	"es", "êtes", "espèce", "dégage", "pues",
	"nègre", "nègres", "macaque", "macaques", "singe", "singes", "esclave", "esclaves", "bamboula", "nique", "pays",
	// the dirt words refused after « sale noir », even after a harmless one
	"suie", "encre", "cambouis", "charbon",
}

// Threats: blocked unless a game follows (see the top of this file).
var threatFR = []string{
	"vais te tuer", "vais vous tuer", "vais te buter", "vais vous buter",
	"vais te égorger", "vais t égorger", "vais te crever", "je te tue", "je te bute",
	"on va te tuer", "on va te buter",
}

var threatNL = []string{
	"maak je dood", "maak jou dood", "ik vermoord je", "ik vermoord jou", "ik ga je vermoorden", "ik steek je neer",
	"ik schiet je neer", "je bent dood",
}

var threatEN = []string{
	"i will kill you", "i ll kill you",
	"m going to kill you", "im going to kill you", "am going to kill you", "i m gonna kill you",
	"i will find you and kill you", "i will hurt you",
}

// Words between a threat and a game: a preposition first, then maybe an article.
var gamePrepositions = []string{"à", "au", "aux", "en", "at", "in", "on", "met", "bij", "op"}
var gameArticles = []string{"la", "le", "les", "l", "un", "une", "the", "a", "de", "het", "een"}

// A threat followed by a game stays refused when one of these words is
// anywhere in the note, before or after it, in any sentence part: a weapon, a
// place or an address, « for real », « then ».
var threatStillWords = []string{
	"couteau", "couteaux", "flingue", "flingues", "arme", "armes", "pistolet", "fusil", "batte", "barre",
	"lame", "kalash", "kalachnikov", "hache", "marteau", "machette", "poignard", "cutter", "sabre", "revolver",
	"knife", "knives", "gun", "guns", "weapon", "weapons", "bat", "blade",
	"axe", "hammer", "machete", "pistol", "rifle",
	"mes", "pistool", "wapen", "geweer",
	"chez", "maison", "sortie", "école", "rue", "parking", "dehors", "habites", "habite", "vis", "adresse",
	"devant", "lycée", "collège", "gare", "parc", "bureau", "travail", "quartier", "porte",
	"house", "home", "outside", "street", "alley", "school", "live", "address", "work", "office",
	"huis", "buiten", "straat", "woont", "woon", "adres",
	"vrai", "réel", "real", "really", "irl", "echt",
	"puis", "après", "ensuite", "then", "after", "daarna", "dan", "nadien",
}

// A game word followed by one of these words is not the game: « at the foot
// of your bed ».
var notGameBefore = map[string][]string{"foot": {"of"}}

// Games and sports, as people write them (one entry may have several words).
// No word that is also a place or a common word (« pool », « course »,
// « switch », « golf », « bowling », « jeu », « console », « dames », « lol »,
// « cod », « pes », « uno », « cards »): see threatStillWords too.
var gameWords = []string{
	"fifa", "mario kart", "mariokart", "smash", "smash bros",
	"fortnite", "call of duty", "warzone", "league of legends", "valorant",
	"minecraft", "among us", "rocket league", "apex", "overwatch", "counter strike", "csgo",
	"tekken", "mortal kombat", "playstation", "xbox", "nintendo switch",
	"ping pong", "pingpong", "tennis de table", "tafeltennis", "tennis", "badminton", "squash", "padel",
	"échecs", "chess", "schaken", "schaak", "dammen", "belote", "poker", "monopoly",
	"scrabble", "cartes", "kaarten", "pétanque", "billard", "billiards", "biljart",
	"babyfoot", "baby foot", "kicker", "flechettes", "fléchettes", "darts", "laser game", "lasergame",
	"paintball", "airsoft", "foot", "football", "soccer", "voetbal", "basket", "basketball",
	"volley", "hockey", "mini golf", "minigolf", "quiz", "blind test",
	"karaoké", "karaoke", "spel", "bras de fer", "armworstelen", "arm wrestling",
}
