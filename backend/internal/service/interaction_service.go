package service

import (
	"context"
	"strings"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

type InteractionService struct {
	repo  *repository.InteractionRepo
	zones zonewatch.Store
}

func NewInteractionService(repo *repository.InteractionRepo, zones zonewatch.Store) *InteractionService {
	return &InteractionService{repo: repo, zones: zones}
}

func (s *InteractionService) ToggleLike(ctx context.Context, messageID, userID string) (*model.LikeResponse, error) {
	return s.repo.ToggleLike(ctx, messageID, userID)
}

func (s *InteractionService) AddComment(ctx context.Context, messageID, userID, content string) (*model.Interaction, error) {
	return s.repo.AddComment(ctx, messageID, userID, strings.TrimSpace(content))
}

func (s *InteractionService) DeleteComment(ctx context.Context, commentID, userID string) error {
	return s.repo.DeleteComment(ctx, commentID, userID)
}

// GetComments lists a message's comments, minus those of people viewerID
// blocked or who blocked viewerID ("" = not signed in).
func (s *InteractionService) GetComments(ctx context.Context, messageID, viewerID string) ([]model.Interaction, error) {
	return s.repo.GetComments(ctx, messageID, viewerID)
}

func (s *InteractionService) ReportMessage(ctx context.Context, messageID, userID, reason, description string) error {
	if err := s.repo.ReportMessage(ctx, messageID, userID, reason, description); err != nil {
		return err
	}

	// Auto-hide: if message has >= 3 reports, hide it
	count, err := s.repo.GetReportCount(ctx, messageID)
	if err != nil {
		return nil // report was saved, don't fail on count error
	}
	if count >= 3 {
		// Le message disparait : les cartes proches doivent se recharger.
		if p, err := s.repo.HideMessage(ctx, messageID); err == nil && p != nil {
			bumpZone(ctx, s.zones, p.Visibility, p.ScheduledAt, p.Latitude, p.Longitude)
		}
	}

	return nil
}

func (s *InteractionService) ToggleReaction(ctx context.Context, messageID, userID, emoji string) (*model.ReactionResponse, error) {
	reacted, err := s.repo.ToggleReaction(ctx, messageID, userID, strings.TrimSpace(emoji))
	if err != nil {
		return nil, err
	}
	reactions, err := s.repo.GetReactionsByMessage(ctx, messageID, userID)
	if err != nil {
		return nil, err
	}
	if reactions == nil {
		reactions = []model.ReactionSummary{}
	}
	return &model.ReactionResponse{Reacted: reacted, Reactions: reactions}, nil
}

func (s *InteractionService) GetReactionsByMessage(ctx context.Context, messageID, userID string) ([]model.ReactionSummary, error) {
	return s.repo.GetReactionsByMessage(ctx, messageID, userID)
}

func (s *InteractionService) GetReactionsByMessages(ctx context.Context, messageIDs []string, userID string) (map[string][]model.ReactionSummary, error) {
	return s.repo.GetReactionsByMessages(ctx, messageIDs, userID)
}
