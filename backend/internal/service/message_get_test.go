package service

import (
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

func TestLabelSponsored(t *testing.T) {
	now := time.Now()
	running := campaign("a", 30, 50, now.Add(time.Hour)) // zone far from the note: still labeled
	ended := campaign("b", 0, 1000, now.Add(-time.Minute))

	m := model.Message{ID: running.Message.ID}
	labelSponsored(&m, []repository.ActiveCampaign{ended, running}, now)
	if !m.IsSponsored || m.AdvertiserName != "Shop a" || m.CampaignID != "a" {
		t.Fatalf("note de campagne non etiquetee: %+v", m)
	}

	m = model.Message{ID: ended.Message.ID}
	labelSponsored(&m, []repository.ActiveCampaign{ended, running}, now)
	if m.IsSponsored || m.AdvertiserName != "" || m.CampaignID != "" {
		t.Fatalf("campagne finie etiquetee: %+v", m)
	}

	m = model.Message{ID: "autre"}
	labelSponsored(&m, nil, now)
	if m.IsSponsored {
		t.Fatal("note ordinaire etiquetee")
	}
}
