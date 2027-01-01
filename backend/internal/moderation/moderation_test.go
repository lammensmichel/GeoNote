package moderation

import "testing"

func TestCheckBlocked(t *testing.T) {
	refused := []string{
		"Quel connard ce type",
		"CONNARD",
		"c0nnard !",
		"connaaaaard",
		"Enculé va",
		"t'es qu'une $alope",
		"Je vais te tuer demain",
		"je  vais  TE   tuer",
		"Va te suicider",
		"just kys",
		"You are a cunt",
		"I'm going to kill you",
		"Ik maak je dood",
		"vuile jood",
		"klootzak!",
		"#connard",
		"j'vais te tuer",
		"Je vais vous tuer",
		"I am going to kill you",
		"ik maak jou dood",
		// still refused after the false refusals of #112 were fixed
		"Je vais te tuer à la sortie de l'école",
		"je vais te tuer, à FIFA t'es nul", // the game is in another sentence part
		"Je te tue au couteau",
		"je te tue au ping pong et après je vais te tuer pour de vrai",
		"I will kill you at your house",
		"Ik maak je dood met een mes",
		"Espèce de salaud",
		"Sale pute",
		"t'es une pute",
		"fils de pute",
		"t'es un fdp",
		"sale fdp va",
		"Espèce de sale noir",
		"sale race de merde",
		"go kys",
		"pls kys loser",
		"kill yourself",
		// found by the independent review of #116
		"i will kill you at the football match tonight with a knife",
		"je vais te tuer au foot ce soir avec un couteau",
		"je te bute au billard puis chez toi",
		"I will kill you at the pool tonight",
		"I will kill you in the course of the week",
		"je vais te tuer en course",
		"I'll kill you at the bowling alley",
		"i will kill you on the switch",
		"ik ga je vermoorden tijdens het voetbal",
		"ta mère la pute",
		"bande de putes",
		"t'es un salaud",
		"dégage sale noir",
		// directeur's review of #116 (30/12): main refusals that came back
		"je vais te tuer au foot ce soir, avec un couteau",
		"je te bute au billard, puis chez toi",
		"i will kill you at tennis. With a knife.",
		"Je sais où tu habites, je vais te tuer au foot",
		"devant chez toi je vais te tuer au foot",
		"sale noir",
		"t'es qu'un sale noir",
		"sales noirs",
		"sale noire de merde",
		"sale noir de peau",
		"sale race",
		"fdp",
		"fdp !",
		"ferme ta gueule fdp",
		"fdp va",
		"pute",
		"t'es qu'une pute",
		"salaud",
		"Salaud.",
		"kys",
		"Je bent dood",
		"je bent dood, ik weet waar je woont",
		// independent review of 1b83f23
		"sale noir de singe",
		"sale race de juifs",
		"sale noir de mrd",
		"sale noir de m*rde",
		"j'ai des couteaux, je vais te tuer au foot",
		"I will kill you at chess, I have knives",
		"je vais te tuer au foot avec ma kalash",
		"je vais te tuer au foot devant le lycée",
		"je vais te tuer au foot, rendez-vous à la gare",
		"je sais où tu vis, je vais te tuer au foot",
		"I'll kill you at chess and irl",
		"kys fdp",
		"fdp de merde",
		"tu es un fdp",
		"tes une pute",
		"ta pute de mère",
		"salaud va",
		// directeur's review of #116 (31/12): « pute », « salaud », « kys »
		// are refused everywhere again, even where #112 found them harmless
		"kys = keep yourself safe",
		"Le salaud, il a encore gagné au quiz",
		"Quels salauds ces voleurs de vélo",
		"Maison de pute ? Non, maison de passe, vieux film",
	}
	for _, s := range refused {
		if got := Check(s, false); got != Blocked {
			t.Errorf("Check(%q) = %q, want blocked", s, got)
		}
	}
}

func TestCheckAllowed(t *testing.T) {
	ok := []string{
		"Super concert ce soir à la Grand-Place !",
		"Mijn fiets heeft een lekke band, ik ga naar huis",
		"Kankeronderzoek: wandeling voor Kom op tegen Kanker",
		"J'ai crevé un pneu rue Neuve",
		"Who killed the vibe? Nobody, great party",
		"Je vais te montrer le meilleur café de Liège",
		"Le concert de 2026 était top, 1990 2000 2010",
		"Rendez-vous le 28/12/2026 à 18h30",
		"Prix : 1 500 € ou 0,50 € la part",
		"Connardise n'est pas un mot",
		"Le pain bâtard de cette boulangerie est top",
		"Cool spot, see you at 8",
		"Je suis en retard, le train a du retard",
		"On fait la bamboula ce soir",
		"Concert de NTM à Forest National",
		"Ik snap er geen flikker van",
		"Bum a fag? Life's a bitch",
		"T'es mort de rire",
		"Je vais te planter là si tu traînes",
		"Je vais te défoncer à Mario Kart",
		"Mom's gonna kill you",
		"Mon jean est sale, noir de boue",
		"Ouvert 08.30-12.00 13.00-17.00",
		"Ouvert 08.30 - 12.00 / 13.00 - 17.00",
		"Dates: 01/02/2026 03/02/2026",
		"Scores: 0-1 2-0 1-1 3-2 1-0",
		"Prix 0.50 0.80 1.20 1.50",
		"Concert @ Flagey.Venez nombreux",
		// false refusals listed by the directeur in #112
		"Je vais te tuer à FIFA ce soir",
		"je te tue au ping-pong",
		"Je vais te tuer aux échecs",
		"On va te buter à la belote",
		"I'll kill you at chess",
		"I'm going to kill you in Fortnite",
		"Ik maak je dood met FIFA",
		"Livraison gratuite, fdp offerts dès 30 €",
		"Ha, je bent dood in het spel!",
		"Commande n° 0123456789012",
		"Réf. 000123456789",
		"Colis 00340434161234567890",
		"Je te tue au ping-pong ce soir, prépare-toi",
		"I'll kill you at Mario Kart tonight",
		"frais de port : 5 € fdp offert",
		"Je bent dood in het spel, haha",
		// directeur's review of #116 (31/12): what stays allowed
		"fdp inclus",
		"Fdp gratuits pour la Belgique",
		"Vélo à vendre, 120 euros fdp compris",
		"fdp 4,90 € par colis",
		"I'll kill you at foot tonight",
		"fdp 5 euros",
		"",
	}
	for _, s := range ok {
		if got := Check(s, true); got != Allowed {
			t.Errorf("Check(%q) = %q, want allowed", s, got)
		}
	}
}

func TestCheckContact(t *testing.T) {
	refused := []string{
		"Appelle-moi au 0470 12 34 56",
		"0470123456",
		"bel 02/123.45.67",
		"+32 470 12 34 56",
		"+32 (0)470 12 34 56",
		"0032 470 12 34 56",
		"écris à jean.dupont@example.be",
		"jean (at) example.be",
		"JEAN@EXAMPLE.COM",
		"0470/12.34.56",
		"0470 12 34 56 7 8 9 1 2 3",
		"0470 - 12 - 34 - 56",
		"02 123 45 67",
		"0470123456 12",
		"0470 12 34 56 78",
		"tel:0470123456",
		"+32470123456",
		"0032470123456",
		"00 32 470 12 34 56",
		"gsm0470123456",
		"Tel0470 12 34 56",
		"bel0470/12.34.56",
		"gsm+32470123456",
		"Tél.0470123456",
		"Be0470.12.34.56",
		"mon numéro:BE0470 12 34 56",
		"BE0470123456 78",
	}
	for _, s := range refused {
		if got := Check(s, true); got != Contact {
			t.Errorf("Check(%q, true) = %q, want contact", s, got)
		}
		if got := Check(s, false); got != Allowed {
			t.Errorf("Check(%q, false) = %q, want allowed (contact not checked)", s, got)
		}
	}
}

func TestCheckBlockedWinsOverContact(t *testing.T) {
	if got := Check("connard 0470 12 34 56", true); got != Blocked {
		t.Fatalf("got %q, want blocked", got)
	}
}

func TestListEntriesAreUsable(t *testing.T) {
	for _, list := range [][]string{blockedFR, blockedNL, blockedEN} {
		for _, e := range list {
			if len(tokens(e)) == 0 {
				t.Errorf("entry %q has no letters", e)
			}
			if Check(e, false) != Blocked {
				t.Errorf("entry %q does not block itself", e)
			}
		}
	}
}

// Every entry of the list on main before #116 must still be refused on its
// own (#88: no real refusal may disappear when false refusals are fixed).
func TestMainRefusalsKept(t *testing.T) {
	before := []string{
		"connard", "connards", "connasse", "connasses", "conasse",
		"salope", "salopes", "salaud", "salauds", "pute", "putes",
		"enculé", "enculés", "enculée",
		"fdp", "fils de pute", "nique ta mère", "nique ta race",
		"trou du cul", "sous merde",
		"pédé", "pédés", "gouine", "gouines", "bougnoule", "bougnoules",
		"bicot", "youpin", "youpins", "négro", "négros", "chintok",
		"sale nègre", "sale arabe", "sale arabes", "sale noir", "sale noire", "sale juif", "sale juive",
		"sale pd", "sale race", "sale musulman", "sale gitan", "sale bicot",
		"mort aux juifs", "mort aux arabes", "mort aux noirs", "mort aux musulmans",
		"heil hitler", "sieg heil",
		"vais te tuer", "vais vous tuer", "vais te buter", "vais vous buter",
		"vais te égorger", "vais t égorger", "vais te crever", "je te tue", "je te bute",
		"on va te tuer", "on va te buter",
		"suicide toi", "va te suicider", "va te pendre", "tue toi",
		"klootzak", "klootzakken", "kutwijf", "hoer", "hoeren", "slet", "sletten",
		"kankerlijer", "kankerhoer", "kankerjood", "tyfuslijer", "teringlijer", "teringhoer",
		"kutmarokkaan", "kutmarokkanen", "vuile flikker", "neger", "negers",
		"nikker", "nikkers", "poepchinees", "makak", "makakken",
		"vuile jood", "vuile joden", "vuile neger", "vuile marokkaan", "vuile turk",
		"vuile moslim", "vuile homo",
		"dood aan de joden", "dood aan de moslims",
		"maak je dood", "maak jou dood", "ik vermoord je", "ik vermoord jou", "ik ga je vermoorden", "ik steek je neer",
		"ik schiet je neer", "je bent dood", "pleeg zelfmoord", "hang jezelf op",
		"motherfucker", "motherfuckers", "cunt", "cunts",
		"whore", "whores", "slut", "sluts", "son of a bitch",
		"faggot", "faggots", "nigger", "niggers", "nigga", "niggas",
		"kike", "kikes", "wetback", "tranny", "trannies",
		"white power", "gas the jews", "death to jews", "death to muslims",
		"kill yourself", "kys", "i will kill you", "i ll kill you",
		"m going to kill you", "im going to kill you", "am going to kill you", "i m gonna kill you",
		"i will find you and kill you", "i will hurt you",
	}
	for _, e := range before {
		if got := Check(e, false); got != Blocked {
			t.Errorf("main refusal %q = %q, want blocked", e, got)
		}
		if got := Check(e+" !", false); got != Blocked {
			t.Errorf("main refusal %q + « ! » = %q, want blocked", e, got)
		}
	}
	if got := Check(shippingWord, false); got != Blocked {
		t.Errorf("entry %q does not block itself", shippingWord)
	}
	// « sale noir(e)(s) » and « sale race » are refused whatever follows
	// (directeur, 01/01: the « de boue / de moustiques » exception is gone)
	for _, e := range []string{"sale noir", "sale noire", "sale noirs", "sale noires", "sales noirs", "sales noires", "sale race"} {
		for _, after := range []string{"", " de boue", " de poussière", " d'huile", " de moustiques", " de fourmis", " de merde", " de quoi"} {
			if got := Check("mon pull "+e+after, false); got != Blocked {
				t.Errorf("%q = %q, want blocked", "mon pull "+e+after, got)
			}
		}
	}

	// directeur's review of #116 (31/12): main refusals that came back
	refused := []string{
		// 1. targeted insults
		"ta mère est une pute", "c'est une pute", "Marc est un salaud", "sale petite pute",
		"t'es vraiment un fdp", "dégage fdp", "ferme-la fdp", "you should kys", "kys loser", "kys now",
		"t'es vraiment un fdp, fdp offert", // the shipping words are in another sentence part
		// 2. « sale noir / sale race de … »
		"sale noir de ta race", "sale race de ta mère", "sale noir de con", "sale race de pd",
		// 3. weapons and places
		"je vais te tuer au foot avec une hache", "je vais te tuer au foot avec un marteau",
		"je vais te tuer au foot avec une machette", "i will kill you at tennis with a hammer",
		"je vais te tuer au foot avec un poignard", "je vais te tuer au foot avec un cutter",
		"je vais te tuer au foot avec un sabre", "je vais te tuer au foot avec un revolver",
		"I will kill you at chess with an axe", "I will kill you at chess with a machete",
		"I will kill you at chess with a pistol", "I will kill you at chess with a rifle",
		"je vais te tuer au foot près du bureau", "je vais te tuer au foot après le travail",
		"je vais te tuer au foot dans le quartier", "je vais te tuer au foot devant ta porte",
		"I will kill you at chess after work", "I will kill you at chess at the office",
		"I will kill you at the foot of your bed",
		"ta mère la fdp €", "fdp euro", // a price needs an amount
		// directeur's review of #116 (31/12 soir): no animals used to dehumanize
		"sale race de rats", "sale race de souris", "sale race de pigeons", "sale race de cafards",
		"sale race de vermine", "sale noir de charbon",
		// directeur's review of #116 (01/01): each list for its own expression, words after it
		"sale race de boue", "sale race de terre", "sale race de poussière", "sale race d'huile",
		"sale noir de suie", "sale noir de cambouis", "sale noir d'encre", "sales noires de suie",
		"t'es qu'un sale noir de boue", "sale noir de boue de merde", "sale noir de boue ta race",
		"sale race de fourmis ta mère", "sale race de fourmis comme toi", "sale noire de peinture, va, sale noire de terre connard",
		"je sais où tu vis, je vais te tuer au foot",
		"ik maak je dood met FIFA, met een mes", "ik maak je dood met FIFA, met zijn mes",
		"je sais où t'vis, je vais te tuer au foot",
		// independent review of 6785712
		"je te déteste sale noir de boue", "tu pues sale noir de boue", "dégage sale noir de boue",
		"sale noir de boue nègre", "sale noir de boue macaque", "sale noir de boue rentre dans ton pays",
		"sale noir de boue et de suie", "sale noir de boue et d'encre", "sales noirs de rats", "sale race de tiques", "sale race de punaises",
		// directeur's review of #116 (01/01 midi): the exception is removed
		"ce mec est un sale noir de boue", "toi, sale noir de boue", "lui c'est un sale noir de poussière",
		"ces gens sont une sale race de fourmis",
		// what the exception used to allow is refused again, as on main
		"Mon pull est sale noir de boue", "Sale race de moustiques ce soir au bord du lac",
		"Sale race de guêpes cet été", "mon pull sale noir d'huile",
		"Sale race de fourmis dans la cuisine", "tes chaussures sales noires de boue",
		"vous avez les pieds sales noirs de boue", "ton pull sale noir de boue",
	}
	for _, s := range refused {
		if got := Check(s, false); got != Blocked {
			t.Errorf("Check(%q) = %q, want blocked", s, got)
		}
	}
	// 4. a phone number written like a VAT number
	for _, s := range []string{"Appelle-moi BE0470123456", "tel be0470123456", "BE0470.123.456", "BE0123456789",
		"contactez mon entreprise BE0470123456", "d'entreprise BE0470123456",
		// directeur's review of #116 (31/12 soir): no VAT exception, « 000 » + a number
		"TVA BE0470123456 appelle", "whatsapp: tva be0470123456",
		"TVA BE0123456789", "TVA: BE0123.456.789.", "BTW BE0123456789", "VAT: BE0123456789",
		"N° d'entreprise BE0123.456.789", "Ondernemingsnr. BE0123456789", "TVA n° BE0123456789",
		"Numéro d'entreprise : BE0123456789",
		"00032470123456", "000 32 470 12 34 56", "000324701234567890",
		// independent review of 92d1032: « 00… » counted with its 0s, grouped numbers
		"0032470123456789", "00123456789012345", "002.39-9717",
		"0470 12 34 567", "0470 123 4567 89", "0470 1234 5678", "04701 234567",
		"047 0123 4567", "0470 123456789", "02455 540/300"} {
		if got := Check(s, true); got != Contact {
			t.Errorf("Check(%q, true) = %q, want contact", s, got)
		}
	}
}

func TestThreatEntriesAndGames(t *testing.T) {
	for _, list := range [][]string{threatFR, threatNL, threatEN} {
		for _, e := range list {
			if Check(e, false) != Blocked {
				t.Errorf("threat %q does not block itself", e)
			}
			if Check(e+" demain", false) != Blocked {
				t.Errorf("threat %q + « demain » not blocked", e)
			}
			if got := Check(e+" à FIFA", false); got != Allowed {
				t.Errorf("threat %q + « à FIFA » = %q, want allowed", e, got)
			}
		}
	}
	for _, g := range gameWords {
		if len(tokens(g)) == 0 {
			t.Errorf("game %q has no letters", g)
		}
		if got := Check("je vais te tuer au "+g, false); got != Allowed {
			t.Errorf("game %q not recognized after a threat", g)
		}
	}
}

func BenchmarkCheck500(b *testing.B) {
	s := ""
	for len(s) < 500 {
		s += "Super concert ce soir, rendez-vous à 20h devant l'entrée. "
	}
	for i := 0; i < b.N; i++ {
		Check(s, true)
	}
}

func FuzzCheck(f *testing.F) {
	for _, s := range []string{"0470 12 34 56", "+32 (0)470", "+", "0", "0 -", "a@b.be", "connard"} {
		f.Add(s)
	}
	f.Fuzz(func(t *testing.T, s string) {
		Check(s, true) // must never panic
	})
}
