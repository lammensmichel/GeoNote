package service

import (
	"context"
	"errors"

	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
)

// ErrBlockSelf: a user cannot block themselves.
var ErrBlockSelf = errors.New("impossible de se bloquer soi-meme")

// BlockService lets a user block or unblock another one (ticket #5).
// Blocking hides, both ways, notes and comments between the two users; the
// queries do the hiding (see repository.blockedBetween).
type BlockService struct {
	repo  *repository.BlockRepo
	cache *cache.RedisCache
}

func NewBlockService(repo *repository.BlockRepo, c *cache.RedisCache) *BlockService {
	return &BlockService{repo: repo, cache: c}
}

func (s *BlockService) Block(ctx context.Context, blockerID, blockedID string) error {
	if blockerID == blockedID {
		return ErrBlockSelf
	}
	if err := s.repo.Block(ctx, blockerID, blockedID); err != nil {
		return err
	}
	s.forgetMaps(ctx, blockerID, blockedID)
	return nil
}

func (s *BlockService) Unblock(ctx context.Context, blockerID, blockedID string) error {
	if blockerID == blockedID {
		return ErrBlockSelf
	}
	if err := s.repo.Unblock(ctx, blockerID, blockedID); err != nil {
		return err
	}
	s.forgetMaps(ctx, blockerID, blockedID)
	return nil
}

func (s *BlockService) ListBlocked(ctx context.Context, blockerID string) ([]repository.BlockedUser, error) {
	return s.repo.ListBlocked(ctx, blockerID)
}

// forgetMaps drops the cached maps of both users: what each one sees changed.
func (s *BlockService) forgetMaps(ctx context.Context, a, b string) {
	s.cache.InvalidateUser(ctx, a)
	s.cache.InvalidateUser(ctx, b)
}
