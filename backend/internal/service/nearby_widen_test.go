package service

import (
	"errors"
	"reflect"
	"testing"
	"time"

	"github.com/mimi6060/GeoNote/backend/internal/model"
)

func TestFetchWidening(t *testing.T) {
	for _, tc := range []struct {
		name          string
		radius, limit int
		counts        map[int]int // notes found per radius
		wantCalls     []int
		wantRadius    int
		wantNotes     int
	}{
		{"assez de notes tout de suite", 1000, 50, map[int]int{1000: 5}, []int{1000}, 1000, 5},
		{"5 km suffit", 1000, 50, map[int]int{1000: 4, 5000: 12}, []int{1000, 5000}, 5000, 12},
		{"toute la ville", 1000, 50, map[int]int{5000: 4, 20000: 9}, []int{1000, 5000, 20000}, 20000, 9},
		{"rien nulle part", 1000, 50, nil, []int{1000, 5000, 20000}, 20000, 0},
		{"petite limite atteinte", 1000, 3, map[int]int{1000: 3}, []int{1000}, 1000, 3},
		{"palier plus petit ignore", 5000, 50, map[int]int{5000: 1, 20000: 2}, []int{5000, 20000}, 20000, 2},
	} {
		t.Run(tc.name, func(t *testing.T) {
			var calls []int
			res, err := fetchWidening(tc.radius, tc.limit, func(r int) ([]model.Message, error) {
				calls = append(calls, r)
				return make([]model.Message, tc.counts[r]), nil
			})
			if err != nil {
				t.Fatal(err)
			}
			if !reflect.DeepEqual(calls, tc.wantCalls) {
				t.Errorf("rayons essayes %v, attendu %v", calls, tc.wantCalls)
			}
			if res.Radius != tc.wantRadius || len(res.Messages) != tc.wantNotes {
				t.Errorf("rayon %d, %d notes ; attendu %d, %d", res.Radius, len(res.Messages), tc.wantRadius, tc.wantNotes)
			}
		})
	}
}

func TestFetchWideningError(t *testing.T) {
	boom := errors.New("boom")
	for _, failAt := range []int{1000, 5000} {
		_, err := fetchWidening(1000, 50, func(r int) ([]model.Message, error) {
			if r == failAt {
				return nil, boom
			}
			return nil, nil
		})
		if !errors.Is(err, boom) {
			t.Errorf("echec a %d m : err = %v", failAt, err)
		}
	}
}

func TestRankScoreUsesRadius(t *testing.T) {
	now := time.Now()
	at := func(d float64) *model.Message { return &model.Message{Distance: &d, CreatedAt: now} }
	if rankScore(at(2000), now, 20000) <= rankScore(at(15000), now, 20000) {
		t.Error("rayon elargi : une note a 2 km doit passer devant une note a 15 km")
	}
	// Up to 1 km nothing changes: 0.4 * distance part + 0.3 for a new note.
	for _, radius := range []int{500, 1000} {
		if got := rankScore(at(500), now, radius); got < 0.499 || got > 0.501 {
			t.Errorf("rayon %d : score %f, attendu 0.5", radius, got)
		}
	}
}
