package service

import (
	"testing"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

func TestMaskMysteries(t *testing.T) {
	newMsgs := func() []model.Message {
		return []model.Message{
			{ID: "std", UserID: "alice", MessageType: "standard", Content: "bonjour"},
			{ID: "mine", UserID: "bob", MessageType: "mystery", Content: "secret de bob"},
			{ID: "open", UserID: "alice", MessageType: "mystery", Content: "deverrouille"},
			{ID: "closed", UserID: "alice", MessageType: "mystery", Content: "ferme #indice", Hashtags: []string{"indice"}, Teaser: "Sous le pont"},
		}
	}
	unlockedByBob := func(id string) bool { return id == "open" }

	got := newMsgs()
	maskMysteries(got, "bob", unlockedByBob)
	want := []string{"bonjour", "secret de bob", "deverrouille", "???"}
	for i, m := range got {
		if m.Content != want[i] {
			t.Errorf("bob, %s: %q, attendu %q", m.ID, m.Content, want[i])
		}
	}

	if got[3].Teaser != "Sous le pont" {
		t.Errorf("l'accroche doit rester visible quand le mystere est verrouille: %q", got[3].Teaser)
	}
	if len(got[3].Hashtags) != 0 {
		t.Errorf("hashtags d'un mystere verrouille renvoyes: %v", got[3].Hashtags)
	}

	got = newMsgs()
	maskMysteries(got, "", func(string) bool {
		t.Fatal("isUnlocked appele sans utilisateur connecte")
		return true
	})
	want = []string{"bonjour", "???", "???", "???"}
	for i, m := range got {
		if m.Content != want[i] {
			t.Errorf("anonyme, %s: %q, attendu %q", m.ID, m.Content, want[i])
		}
	}
}
