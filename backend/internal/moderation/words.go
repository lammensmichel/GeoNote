package moderation

// Blocked words and expressions, FR / NL / EN (#88): insults, threats and
// hate. To add one, write it as people type it, one entry per line, in the
// right language list: case, accents, apostrophes and punctuation do not
// matter (« Je vais te tuer ! » = « je vais te tuer »). An entry of one word
// blocks that exact word only (« connard », not « connardise »); an entry of
// several words blocks that sequence of words.
//
// Before adding a word, check that it is not also an everyday word in one of
// the three languages (FR « crever » a tyre, « bâtard » a bread, NL « kanker » cancer, EN « chink
// in the armour »): a false refusal annoys more than a missed insult, which
// can still be reported. Never add the name of a real person.
// Test cases: moderation_test.go.

var blockedFR = []string{
	// insultes
	"connard", "connards", "connasse", "connasses", "conasse",
	"salope", "salopes", "salaud", "salauds", "pute", "putes",
	"enculé", "enculés", "enculée",
	"fdp", "ntm", "fils de pute", "nique ta mère", "nique ta race",
	"trou du cul", "sous merde",
	// haine
	"pédé", "pédés", "gouine", "gouines", "bougnoule", "bougnoules",
	"bicot", "youpin", "youpins", "négro", "négros", "nègre", "nègres",
	"bamboula", "chintok",
	"sale arabe", "sale arabes", "sale noir", "sale noire", "sale juif", "sale juive",
	"sale pd", "sale race", "sale musulman", "sale gitan", "sale bicot",
	"mort aux juifs", "mort aux arabes", "mort aux noirs", "mort aux musulmans",
	"heil hitler", "sieg heil",
	// menaces
	"je vais te tuer", "je vais te buter", "je vais te crever", "je vais te défoncer",
	"je vais te planter", "je vais te égorger", "je vais t égorger", "je te tue", "je te bute",
	"on va te tuer", "on va te buter", "t es mort",
	"suicide toi", "va te suicider", "va te pendre", "tue toi",
}

var blockedNL = []string{
	// beledigingen
	"klootzak", "klootzakken", "kutwijf", "hoer", "hoeren", "slet", "sletten",
	"kankerlijer", "kankerhoer", "kankerjood", "tyfuslijer", "teringlijer", "teringhoer",
	// haat
	"kutmarokkaan", "kutmarokkanen", "flikker", "flikkers", "neger", "negers",
	"nikker", "nikkers", "poepchinees", "makak", "makakken",
	"vuile jood", "vuile joden", "vuile neger", "vuile marokkaan", "vuile turk",
	"vuile moslim", "vuile homo",
	"dood aan de joden", "dood aan de moslims",
	// bedreigingen
	"ik maak je dood", "ik vermoord je", "ik ga je vermoorden", "ik steek je neer",
	"ik schiet je neer", "je bent dood", "pleeg zelfmoord", "hang jezelf op",
}

var blockedEN = []string{
	// insults
	"motherfucker", "motherfuckers", "cunt", "cunts", "bitch", "bitches",
	"whore", "whores", "slut", "sluts", "son of a bitch",
	// hate
	"faggot", "faggots", "fag", "fags", "nigger", "niggers", "nigga", "niggas",
	"retard", "retards", "kike", "kikes", "wetback", "tranny", "trannies",
	"white power", "gas the jews", "death to jews", "death to muslims",
	// threats
	"kill yourself", "kys", "go kill yourself", "i will kill you", "i ll kill you",
	"i m going to kill you", "im going to kill you", "gonna kill you",
	"i will find you and kill you", "i will hurt you",
}
