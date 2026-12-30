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
	"salope", "salopes",
	// « salaud » and « pute » alone are too often friendly or about things
	// (« le salaud, il a gagné ») : only aimed at someone
	"espèce de salaud", "sale salaud", "gros salaud", "bande de salauds",
	"sale pute", "sales putes", "espèce de pute", "grosse pute", "t es une pute", "tu es une pute",
	"bande de putes", "ta mère la pute", "t es un salaud", "tu es un salaud",
	"enculé", "enculés", "enculée",
	// « fdp » alone is also « frais de port »
	"fils de pute", "sale fdp", "espèce de fdp", "gros fdp", "bande de fdp", "t es un fdp",
	"nique ta mère", "nique ta race",
	"trou du cul", "sous merde",
	// haine
	"pédé", "pédés", "gouine", "gouines", "bougnoule", "bougnoules",
	"bicot", "youpin", "youpins", "négro", "négros", "chintok",
	// « sale noir » alone can be a colour (« un pull sale noir ») and « sale
	// race » an animal (« sale race de moustiques »)
	"sale nègre", "sale arabe", "sale arabes", "sale juif", "sale juive",
	"espèce de sale noir", "espèce de sale noire", "sale noir de merde", "sale noire de merde",
	"dégage sale noir", "dégage sale noire", "casse toi sale noir", "casse toi sale noire",
	"sale race de merde",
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
	// aanzetten tot zelfmoord (« je bent dood » alone is also a game or a joke)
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
	// incitement to suicide (« kys » alone is also « keep yourself safe »)
	"kill yourself", "go kys", "just kys", "pls kys", "please kys",
}

// Threats: blocked unless a game follows (see the top of this file).
var threatFR = []string{
	"vais te tuer", "vais vous tuer", "vais te buter", "vais vous buter",
	"vais te égorger", "vais t égorger", "vais te crever", "je te tue", "je te bute",
	"on va te tuer", "on va te buter",
}

var threatNL = []string{
	"maak je dood", "maak jou dood", "ik vermoord je", "ik vermoord jou", "ik ga je vermoorden", "ik steek je neer",
	"ik schiet je neer",
}

var threatEN = []string{
	"i will kill you", "i ll kill you",
	"m going to kill you", "im going to kill you", "am going to kill you", "i m gonna kill you",
	"i will find you and kill you", "i will hurt you",
}

// Words between a threat and a game: a preposition first, then maybe an article.
var gamePrepositions = []string{"à", "au", "aux", "en", "at", "in", "on", "with", "met", "bij", "op"}
var gameArticles = []string{"la", "le", "les", "l", "un", "une", "the", "a", "de", "het", "een"}

// A threat followed by a game stays refused when one of these words comes
// later in the same sentence part: a weapon, a place, « for real », « then ».
var threatStillWords = []string{
	"couteau", "flingue", "arme", "pistolet", "fusil", "batte", "barre",
	"knife", "gun", "weapon", "bat",
	"mes", "pistool", "wapen", "geweer",
	"chez", "maison", "sortie", "école", "rue", "parking", "dehors",
	"house", "home", "outside", "street", "alley", "school",
	"huis", "buiten", "straat",
	"vrai", "réel", "real", "really", "echt",
	"puis", "après", "ensuite", "then", "after", "daarna", "dan", "nadien",
}

// Games and sports, as people write them (one entry may have several words).
// No word that is also a place or a common word (« pool », « course »,
// « switch », « golf », « bowling », « jeu »): see threatStillWords too.
var gameWords = []string{
	"console", "fifa", "pes", "mario kart", "mariokart", "smash", "smash bros",
	"fortnite", "call of duty", "cod", "warzone", "lol", "league of legends", "valorant",
	"minecraft", "among us", "rocket league", "apex", "overwatch", "counter strike", "csgo",
	"tekken", "mortal kombat", "playstation", "xbox", "nintendo switch",
	"ping pong", "pingpong", "tennis de table", "tafeltennis", "tennis", "badminton", "squash", "padel",
	"échecs", "chess", "schaken", "schaak", "dames", "dammen", "belote", "poker", "uno", "monopoly",
	"scrabble", "cartes", "cards", "kaarten", "pétanque", "billard", "billiards", "biljart",
	"babyfoot", "baby foot", "kicker", "flechettes", "fléchettes", "darts", "laser game", "lasergame",
	"paintball", "airsoft", "foot", "football", "soccer", "voetbal", "basket", "basketball",
	"volley", "hockey", "mini golf", "minigolf", "quiz", "blind test",
	"karaoké", "karaoke", "bras de fer", "armworstelen", "arm wrestling",
}
