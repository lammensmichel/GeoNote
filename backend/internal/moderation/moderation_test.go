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
