package service

import (
	"context"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// GetByID returns one note as viewerID ("" = not signed in) may see it, for
// the links shared from the app (#66). Same visibility rule as the comments
// (CanSeeMessage): repository.ErrNotFound when the note does not exist, was
// deleted, expired, hidden, is private or not yet revealed, without saying
// which. A mystery keeps "???" and no hashtags until the viewer opened it.
// A note under a running campaign is labeled as an ad, like on the map.
func (s *MessageService) GetByID(ctx context.Context, messageID, viewerID string) (*model.Message, error) {
	m, unlocked, err := s.repo.GetVisible(ctx, messageID, viewerID)
	if err != nil {
		return nil, err
	}
	one := []model.Message{*m}
	maskMysteries(one, viewerID, func(string) bool { return unlocked })
	if s.sponsored != nil {
		now := time.Now()
		labelSponsored(&one[0], s.sponsored.active(ctx, now), now)
	}
	s.addReactions(ctx, one, viewerID, func(*model.Message) bool { return true })
	return &one[0], nil
}

// labelSponsored marks m as an ad when a campaign still running at now shows
// it, wherever the viewer is: a sponsored note is never shown unlabeled.
func labelSponsored(m *model.Message, campaigns []repository.ActiveCampaign, now time.Time) {
	live, _ := splitSponsored(nil, campaigns, now)
	for _, c := range live {
		if c.Message.ID == m.ID {
			m.IsSponsored = true
			m.AdvertiserName = c.AdvertiserName
			m.CampaignID = c.ID
			return
		}
	}
}
