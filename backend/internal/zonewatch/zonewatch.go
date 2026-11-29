// Package zonewatch remplace le WebSocket : un compteur par case de grille
// (~1 km) augmente quand un message public y apparait ou y disparait.
// L'appli demande regulierement la « version » de sa zone (somme des
// compteurs des cases qui la couvrent) et ne recharge la carte que si elle a
// change. Ca marche sur Vercel (aucune connexion longue, etat partage dans
// Redis) et seuls les utilisateurs proches rechargent, pas toute la Belgique.
package zonewatch

import (
	"context"
	"fmt"
	"math"
	"strconv"
	"sync"
	"time"

	"github.com/redis/go-redis/v9"
)

const (
	// CellDeg : taille d'une case en degres (~1,1 km en latitude, ~0,7 km en
	// longitude en Belgique).
	CellDeg = 0.01
	// MaxRadius : rayon maximal surveille, aligne sur /messages/nearby.
	MaxRadius = 1000
	// keyTTL : un compteur sans activite disparait (les messages expirent en 24 h).
	keyTTL     = 48 * time.Hour
	keyPrefix  = "zv:"
	metersLat  = 111_320.0
	minCosLat  = 0.01
	maxCellsAx = 8 // garde-fou : au plus 8 x 8 cases par requete
)

// Cell identifie une case de la grille.
type Cell struct{ I, J int64 }

func (c Cell) key() string {
	return keyPrefix + strconv.FormatInt(c.I, 10) + ":" + strconv.FormatInt(c.J, 10)
}

// CellOf renvoie la case qui contient le point.
func CellOf(lat, lng float64) Cell {
	return Cell{I: int64(math.Floor(lat / CellDeg)), J: int64(math.Floor(lng / CellDeg))}
}

// Cells renvoie les cases qui couvrent le carre englobant le cercle
// (lat, lng, radius). Le rayon est borne a [1, MaxRadius] metres.
func Cells(lat, lng float64, radius int) []Cell {
	if radius < 1 {
		radius = 1
	}
	if radius > MaxRadius {
		radius = MaxRadius
	}
	dLat := float64(radius) / metersLat
	dLng := float64(radius) / (metersLat * math.Max(math.Cos(lat*math.Pi/180), minCosLat))

	lo, hi := CellOf(lat-dLat, lng-dLng), CellOf(lat+dLat, lng+dLng)
	if hi.I-lo.I >= maxCellsAx {
		hi.I = lo.I + maxCellsAx - 1
	}
	if hi.J-lo.J >= maxCellsAx {
		hi.J = lo.J + maxCellsAx - 1
	}
	cells := make([]Cell, 0, (hi.I-lo.I+1)*(hi.J-lo.J+1))
	for i := lo.I; i <= hi.I; i++ {
		for j := lo.J; j <= hi.J; j++ {
			cells = append(cells, Cell{I: i, J: j})
		}
	}
	return cells
}

// Store garde les compteurs.
type Store interface {
	// Bump signale un changement visible au point (lat, lng).
	Bump(ctx context.Context, lat, lng float64) error
	// Version renvoie la version de la zone ; elle change des qu'une case
	// de la zone a change.
	Version(ctx context.Context, lat, lng float64, radius int) (int64, error)
}

// New renvoie un Store Redis (partage entre instances) ou, sans Redis, un
// Store en memoire (une seule instance, suffisant en dev).
func New(client *redis.Client) Store {
	if client == nil {
		return NewMemory()
	}
	return &redisStore{client: client}
}

type redisStore struct{ client *redis.Client }

func (s *redisStore) Bump(ctx context.Context, lat, lng float64) error {
	k := CellOf(lat, lng).key()
	pipe := s.client.TxPipeline()
	pipe.Incr(ctx, k)
	pipe.Expire(ctx, k, keyTTL)
	_, err := pipe.Exec(ctx)
	return err
}

func (s *redisStore) Version(ctx context.Context, lat, lng float64, radius int) (int64, error) {
	cells := Cells(lat, lng, radius)
	keys := make([]string, len(cells))
	for i, c := range cells {
		keys[i] = c.key()
	}
	vals, err := s.client.MGet(ctx, keys...).Result()
	if err != nil {
		return 0, err
	}
	var sum int64
	for _, v := range vals {
		str, ok := v.(string)
		if !ok {
			continue // case jamais touchee
		}
		n, err := strconv.ParseInt(str, 10, 64)
		if err != nil {
			return 0, fmt.Errorf("compteur de zone invalide")
		}
		sum += n
	}
	return sum, nil
}

// Memory est un Store en memoire, pour le dev et les tests.
type Memory struct {
	mu     sync.Mutex
	counts map[Cell]int64
}

func NewMemory() *Memory { return &Memory{counts: map[Cell]int64{}} }

func (m *Memory) Bump(_ context.Context, lat, lng float64) error {
	m.mu.Lock()
	m.counts[CellOf(lat, lng)]++
	m.mu.Unlock()
	return nil
}

func (m *Memory) Version(_ context.Context, lat, lng float64, radius int) (int64, error) {
	m.mu.Lock()
	defer m.mu.Unlock()
	var sum int64
	for _, c := range Cells(lat, lng, radius) {
		sum += m.counts[c]
	}
	return sum, nil
}
