package service

import (
	"context"
	"errors"
	"strings"

	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

// ErrBlocked: the caller and the author of the note blocked each other, so
// the caller cannot like, react to or comment on it.
var ErrBlocked = errors.New("interaction impossible: utilisateur bloque")

type InteractionService struct {
	repo   *repository.InteractionRepo
	zones  zonewatch.Store
	blocks *repository.BlockRepo
}

func NewInteractionService(repo *repository.InteractionRepo, zones zonewatch.Store) *InteractionService {
	return &InteractionService{repo: repo, zones: zones}
}

// WithBlocks makes likes, reactions and comments refuse notes of people the
// caller blocked or who blocked the caller (ticket #5).
func (s *InteractionService) WithBlocks(blocks *repository.BlockRepo) *InteractionService {
	s.blocks = blocks
	return s
}

func (s *InteractionService) checkNotBlocked(ctx context.Context, messageID, userID string) error {
	if s.blocks == nil {
		return nil
	}
	blocked, err := s.blocks.BlockedWithAuthor(ctx, messageID, userID)
	if err != nil {
		return err
	}
	if blocked {
		return ErrBlocked
	}
	return nil
}

func (s *InteractionService) ToggleLike(ctx context.Context, messageID, userID string) (*model.LikeResponse, error) {
	if err := s.checkNotBlocked(ctx, messageID, userID); err != nil {
		return nil, err
	}
	return s.repo.ToggleLike(ctx, messageID, userID)
}

func (s *InteractionService) AddComment(ctx context.Context, messageID, userID, content string) (*model.Interaction, error) {
	if err := s.checkNotBlocked(ctx, messageID, userID); err != nil {
		return nil, err
	}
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
	if err := s.checkNotBlocked(ctx, messageID, userID); err != nil {
		return nil, err
	}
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
