package service

import (
	"context"
	"sort"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/cache"
	"github.com/mimi6060/GeoNote/backend/internal/model"
	"github.com/mimi6060/GeoNote/backend/internal/moderation"
	"github.com/mimi6060/GeoNote/backend/internal/repository"
	"github.com/mimi6060/GeoNote/backend/internal/zonewatch"
)

// MaxAdminReports: notes listed by GET /api/v1/admin/reports. The database is
// asked for adminReportsScan rows so that an old note the word filter now
// refuses is not cut before it is sorted among the urgent ones.
const (
	MaxAdminReports  = 100
	adminReportsScan = 500
)

// ModerationStore is what the moderation tool needs from the database
// (repository.ModerationRepo).
type ModerationStore interface {
	OpenReports(ctx context.Context, limit int) ([]model.AdminReport, error)
	Moderate(ctx context.Context, messageID, action string) (*repository.MessagePlace, error)
	BanAuthor(ctx context.Context, messageID string) ([]repository.MessagePlace, error)
}

// AdminModerationService: reports to handle and the moderators' decisions (#89).
type AdminModerationService struct {
	store ModerationStore
	cache *cache.RedisCache
	zones zonewatch.Store
}

func NewAdminModerationService(store ModerationStore, c *cache.RedisCache, zones zonewatch.Store) *AdminModerationService {
	return &AdminModerationService{store: store, cache: c, zones: zones}
}

// OpenReports: the reported notes, urgent ones first (a « harassment »
// report, or a text the word filter refuses today), then the most recently
// reported.
func (s *AdminModerationService) OpenReports(ctx context.Context) ([]model.AdminReport, error) {
	reports, err := s.store.OpenReports(ctx, adminReportsScan)
	if err != nil {
		return nil, err
	}
	for i := range reports {
		a := &reports[i]
		a.Urgent = a.Reasons["harassment"] > 0 || moderation.Check(a.Content, false) == moderation.Blocked
	}
	sort.SliceStable(reports, func(i, j int) bool { return reports[i].Urgent && !reports[j].Urgent })
	if len(reports) > MaxAdminReports {
		reports = reports[:MaxAdminReports]
	}
	return reports, nil
}

// Moderate applies a decision (model.Moderation*) and refreshes the maps: the
// note appears or disappears there. repository.ErrNotFound if it is gone.
func (s *AdminModerationService) Moderate(ctx context.Context, messageID, action string) error {
	if action == model.ModerationBan {
		return s.ban(ctx, messageID)
	}
	p, err := s.store.Moderate(ctx, messageID, action)
	if err != nil {
		return err
	}
	if s.cache != nil {
		s.cache.InvalidateZone(ctx)
	}
	bumpZone(ctx, s.zones, p.Visibility, p.ScheduledAt, p.Latitude, p.Longitude)
	return nil
}

// ban: the author of the note is banned and all their notes disappear from
// the maps. One zone bump per zonewatch cell, however many notes it held.
func (s *AdminModerationService) ban(ctx context.Context, messageID string) error {
	places, err := s.store.BanAuthor(ctx, messageID)
	if err != nil {
		return err
	}
	if s.cache != nil {
		s.cache.InvalidateZone(ctx)
	}
	seen := make(map[zonewatch.Cell]bool)
	now := time.Now()
	for _, p := range places {
		if p.Visibility != "public" || (p.ScheduledAt != nil && p.ScheduledAt.After(now)) {
			continue // never on the maps: nothing to refresh (as bumpZone)
		}
		c := zonewatch.CellOf(p.Latitude, p.Longitude)
		if seen[c] {
			continue
		}
		seen[c] = true
		bumpZone(ctx, s.zones, p.Visibility, p.ScheduledAt, p.Latitude, p.Longitude)
	}
	return nil
}
