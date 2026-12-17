package service

import (
	"context"
	"log"
	"math"
	"math/rand"
	"slices"
	"sort"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

type MessageService struct {
	repo            *repository.MessageRepo
	gamRepo         *repository.GamificationRepo
	interactionRepo *repository.InteractionRepo
	cache           *cache.RedisCache
	zones           zonewatch.Store
	sponsored       *sponsoredCache     // nil = no sponsored notes (EnableSponsored)
	blocks          BlockedAuthorSource // nil = no ad filtering by block (WithBlocks)
}

func NewMessageService(repo *repository.MessageRepo, gamRepo *repository.GamificationRepo, interactionRepo *repository.InteractionRepo, c *cache.RedisCache, zones zonewatch.Store) *MessageService {
	return &MessageService{repo: repo, gamRepo: gamRepo, interactionRepo: interactionRepo, cache: c, zones: zones}
}

func (s *MessageService) bumpZone(ctx context.Context, visibility string, scheduledAt *time.Time, lat, lng float64) {
	bumpZone(ctx, s.zones, visibility, scheduledAt, lat, lng)
}

// bumpZone signale aux appareils proches qu'ils doivent recharger la carte.
// Seuls les changements visibles par tous comptent : un message prive ou une
// capsule pas encore revelee ne doit rien laisser deviner.
func bumpZone(ctx context.Context, zones zonewatch.Store, visibility string, scheduledAt *time.Time, lat, lng float64) {
	if zones == nil || visibility != "public" || (scheduledAt != nil && scheduledAt.After(time.Now())) {
		return
	}
	if err := zones.Bump(ctx, lat, lng); err != nil {
		log.Printf("[zonewatch] bump echoue: %v", err)
	}
}

// ZoneVersion renvoie la version de la zone (voir package zonewatch).
func (s *MessageService) ZoneVersion(ctx context.Context, lat, lng float64, radius int) (int64, error) {
	return s.zones.Version(ctx, lat, lng, radius)
}

func (s *MessageService) Create(ctx context.Context, userID string, req model.CreateMessageRequest) (*model.Message, error) {
	msg, err := s.repo.Create(ctx, userID, req)
	if err != nil {
		return nil, err
	}

	s.cache.InvalidateZone(ctx)
	s.bumpZone(ctx, msg.Visibility, msg.ScheduledAt, msg.Latitude, msg.Longitude)

	// Update gamification: streak + badges
	if s.gamRepo != nil {
		s.gamRepo.RecordPost(ctx, userID, req.Latitude, req.Longitude)
		s.gamRepo.CheckAndAwardBadges(ctx, userID)
		if req.MessageType == "capsule" {
			s.gamRepo.AwardBadge(ctx, userID, "capsule_creator")
		}
	}

	return msg, nil
}

// GetNearby returns the notes around a point and the radius really used: with
// q.Widen, the search grows when there are too few notes (see fetchWidening).
// Widen is ignored with a hashtag: that filter runs after the SQL limit, so
// the number of matches says nothing about how empty the place is.
// Sponsored notes (EnableSponsored) are added after the grid cache, so the
// cache only ever holds ordinary notes. A hashtag search gets no ad, and the
// notes of running campaigns are removed from it (never shown unlabeled).
// The list can thus hold up to q.Limit notes plus the ads (1 per 8 items).
func (s *MessageService) GetNearby(ctx context.Context, q model.NearbyQuery) ([]model.Message, int, error) {
	messages, radius, err := s.getNearbyOrganic(ctx, q)
	if err != nil || s.sponsored == nil {
		return messages, radius, err
	}
	now := time.Now()
	campaigns := s.sponsored.active(ctx, now)
	if len(campaigns) == 0 {
		return messages, radius, nil
	}
	if q.Hashtag != "" {
		return removeSponsored(messages, campaigns, now), radius, nil
	}
	// Remove the unlabeled copies with every campaign, then insert only the
	// ads the caller may see (none from a user blocked either way).
	messages = removeSponsored(messages, campaigns, now)
	if len(messages) < sponsoredEvery-1 { // no room for an ad: skip the block check
		return messages, radius, nil
	}
	shown := s.withoutBlockedAuthors(ctx, campaigns, q, now)
	rng := rand.New(rand.NewSource(now.UnixNano()))
	messages = addSponsored(messages, shown, q.Latitude, q.Longitude, now, rng)
	s.addReactions(ctx, messages, q.UserID, func(m *model.Message) bool { return m.IsSponsored })
	return messages, radius, nil
}

// addReactions fills the reactions of the notes selected by want.
func (s *MessageService) addReactions(ctx context.Context, messages []model.Message, userID string, want func(*model.Message) bool) {
	if s.interactionRepo == nil {
		return
	}
	var ids []string
	for i := range messages {
		if want(&messages[i]) {
			ids = append(ids, messages[i].ID)
		}
	}
	if len(ids) == 0 {
		return
	}
	reactionsMap, err := s.interactionRepo.GetReactionsByMessages(ctx, ids, userID)
	if err != nil || reactionsMap == nil {
		return
	}
	for i := range messages {
		if r, ok := reactionsMap[messages[i].ID]; ok && want(&messages[i]) {
			messages[i].Reactions = r
		}
	}
}

func (s *MessageService) getNearbyOrganic(ctx context.Context, q model.NearbyQuery) ([]model.Message, int, error) {
	if q.Radius <= 0 {
		q.Radius = 1000
	}
	if q.Limit <= 0 || q.Limit > 50 {
		q.Limit = 50
	}
	widen := q.Widen && q.Hashtag == ""

	// Grid cache
	cacheable := q.Hashtag == "" && (q.Sort == "" || q.Sort == "distance")
	key := cache.GridKey(q.Latitude, q.Longitude, q.Radius, q.UserID)
	if widen {
		key = cache.WidenedGridKey(q.Latitude, q.Longitude, q.Radius, q.UserID)
	}
	if cacheable {
		var cached nearbyResult
		if err := s.cache.Get(ctx, key, &cached); err == nil {
			log.Printf("[cache] HIT %s (%d messages)", key, len(cached.Messages))
			return cached.Messages, cached.Radius, nil
		}
	}

	fetch := func(radius int) ([]model.Message, error) {
		fq := q
		fq.Radius = radius
		return s.repo.GetNearby(ctx, fq)
	}
	var messages []model.Message
	var err error
	radius := q.Radius
	if widen {
		var res nearbyResult
		res, err = fetchWidening(q.Radius, q.Limit, fetch)
		messages, radius = res.Messages, res.Radius
	} else {
		messages, err = fetch(q.Radius)
	}
	if err != nil {
		return nil, 0, err
	}

	// Hide mystery message content for users who haven't unlocked them
	hasMaskedMystery := false
	for i := range messages {
		if messages[i].MessageType == "mystery" {
			if q.UserID == "" || messages[i].UserID != q.UserID {
				// Check if unlocked
				if q.UserID != "" {
					unlocked, _ := s.repo.IsUnlocked(ctx, messages[i].ID, q.UserID)
					if unlocked {
						continue
					}
				}
				messages[i].Content = "???"
				messages[i].Hashtags = []string{} // tirés du texte verrouillé
				hasMaskedMystery = true
			}
		}
	}

	// Enrich messages with reactions
	s.addReactions(ctx, messages, q.UserID, func(*model.Message) bool { return true })

	// Ranking
	switch q.Sort {
	case "recent":
		sort.Slice(messages, func(i, j int) bool {
			return messages[i].CreatedAt.After(messages[j].CreatedAt)
		})
	case "popular":
		sort.Slice(messages, func(i, j int) bool {
			return messages[i].LikesCount > messages[j].LikesCount
		})
	default:
		now := time.Now()
		sort.Slice(messages, func(i, j int) bool {
			return rankScore(&messages[i], now, radius) > rankScore(&messages[j], now, radius)
		})
	}

	// Cache store — skip caching if any mystery content was masked to avoid cache poisoning
	if cacheable && !hasMaskedMystery {
		if err := s.cache.Set(ctx, key, nearbyResult{Messages: messages, Radius: radius}); err != nil {
			log.Printf("[cache] erreur SET: %v", err)
		}
	}

	return messages, radius, nil
}

// rankScore mixes distance, likes and recency. The distance part goes from 1
// (here) to 0 at the edge of the search radius, or at 1 km for smaller ones.
func rankScore(m *model.Message, now time.Time, radius int) float64 {
	maxDist := math.Max(float64(radius), 1000.0)
	dist := maxDist
	if m.Distance != nil && *m.Distance > 0 {
		dist = *m.Distance
	}
	distScore := 1.0 - math.Min(dist, maxDist)/maxDist
	likesScore := math.Log1p(float64(m.LikesCount)) / 5.0
	hours := now.Sub(m.CreatedAt).Hours()
	recencyScore := math.Exp(-hours / 8.66)
	return distScore*0.4 + likesScore*0.3 + recencyScore*0.3
}

func (s *MessageService) Delete(ctx context.Context, id, userID string) error {
	del, err := s.repo.Delete(ctx, id, userID)
	if err != nil {
		return err
	}
	s.cache.InvalidateZone(ctx)
	s.bumpZone(ctx, del.Visibility, del.ScheduledAt, del.Latitude, del.Longitude)
	return nil
}

// GetByUser lists ownerID's messages as seen by viewerID ("" = not signed
// in). The author sees everything; anyone else sees only public, visible,
// revealed messages, with mystery content masked until they unlocked it.
func (s *MessageService) GetByUser(ctx context.Context, ownerID, viewerID string) ([]model.Message, error) {
	isOwner := viewerID != "" && viewerID == ownerID
	messages, err := s.repo.GetByUser(ctx, ownerID, viewerID, !isOwner)
	if err != nil || isOwner {
		return messages, err
	}
	maskMysteries(messages, viewerID, func(messageID string) bool {
		unlocked, err := s.repo.IsUnlocked(ctx, messageID, viewerID)
		return err == nil && unlocked
	})
	return messages, nil
}

// maskMysteries replaces the content of mystery messages with "???" (and
// drops their hashtags, which come from that text) unless
// viewerID wrote them or has unlocked them. isUnlocked is only called for
// mystery messages of other users when viewerID is set.
func maskMysteries(messages []model.Message, viewerID string, isUnlocked func(messageID string) bool) {
	for i := range messages {
		m := &messages[i]
		if m.MessageType != "mystery" || (viewerID != "" && m.UserID == viewerID) {
			continue
		}
		if viewerID != "" && isUnlocked(m.ID) {
			continue
		}
		m.Content = "???"
		m.Hashtags = []string{} // extracted from the locked text
	}
}

// UnlockMystery attempts to unlock a mystery message (user must be within mystery_radius).
func (s *MessageService) UnlockMystery(ctx context.Context, messageID, userID string, userLat, userLng float64) (*model.Message, bool, error) {
	// Get all nearby messages and find the target
	messages, err := s.repo.GetNearby(ctx, model.NearbyQuery{
		Latitude: userLat, Longitude: userLng, Radius: 1000, Limit: 100, UserID: userID,
	})
	if err != nil {
		return nil, false, err
	}

	i := slices.IndexFunc(messages, func(m model.Message) bool { return m.ID == messageID })
	if i < 0 {
		return nil, false, repository.ErrNotFound
	}
	target := &messages[i]
	if target.MessageType != "mystery" {
		return target, false, nil
	}

	// Too far (or distance unknown): the text stays masked, as on the map
	// (#70). The author and those who already opened it keep the real text.
	if target.Distance == nil || *target.Distance > float64(target.MysteryRadius) {
		maskMysteries(messages[i:i+1], userID, func(id string) bool {
			unlocked, err := s.repo.IsUnlocked(ctx, id, userID)
			return err == nil && unlocked
		})
		return target, false, nil
	}

	newlyUnlocked, err := s.repo.UnlockMystery(ctx, messageID, userID)
	if err != nil {
		return nil, false, err
	}

	if newlyUnlocked && s.gamRepo != nil {
		s.gamRepo.RecordUnlock(ctx, userID)
		s.gamRepo.CheckAndAwardBadges(ctx, userID)
	}

	// Return full content — re-fetch from DB since target.Content may have been masked
	realContent, err := s.repo.GetMessageContent(ctx, messageID)
	if err == nil {
		target.Content = realContent
	}
	return target, newlyUnlocked, nil
}

// GetHeatmap returns zone activity data.
func (s *MessageService) GetHeatmap(ctx context.Context, lat, lng float64, radius int) ([]model.HeatmapPoint, error) {
	if radius > 5000 {
		radius = 5000
	}
	return s.repo.GetHeatmap(ctx, lat, lng, radius)
}

// GetLeaderboard returns local rankings.
func (s *MessageService) GetLeaderboard(ctx context.Context, lat, lng float64, radius, limit int) ([]model.LeaderboardEntry, error) {
	if radius > 10000 {
		radius = 10000
	}
	if limit > 50 {
		limit = 50
	}
	return s.repo.GetLeaderboard(ctx, lat, lng, radius, limit)
}

// DetectEvents returns active event clusters nearby.
func (s *MessageService) DetectEvents(ctx context.Context, lat, lng float64, radius int) ([]model.Event, error) {
	if radius > 10000 {
		radius = 10000
	}
	return s.repo.DetectEvents(ctx, lat, lng, radius)
}
