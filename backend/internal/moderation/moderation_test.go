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
		"kys",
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
