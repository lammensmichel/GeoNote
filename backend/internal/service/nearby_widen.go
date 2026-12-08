package service

import "github.com/mimi6060/GeoNote/backend/internal/model"

// minNearby: below this many notes the map looks empty, so a widened search
// moves on to the next radius.
const minNearby = 5

// widenRadii are the radii (meters) tried after the requested one:
// neighbourhood, then city.
var widenRadii = []int{5000, 20000}

// nearbyResult is what GetNearby returns and caches. Radius is the radius
// really used, larger than the requested one when the search was widened.
type nearbyResult struct {
	Messages []model.Message `json:"messages"`
	Radius   int             `json:"radius"`
}

// fetchWidening calls fetch with radius, then with each larger radius of
// widenRadii, until it returns enough notes. Most requests stop at the first
// call: only places with few notes pay for the next ones, and the 20 km query
// only runs when 5 km was not enough.
func fetchWidening(radius, limit int, fetch func(radius int) ([]model.Message, error)) (nearbyResult, error) {
	// A caller asking for 3 notes has enough with 3.
	enough := min(minNearby, limit)
	messages, err := fetch(radius)
	if err != nil {
		return nearbyResult{}, err
	}
	for _, r := range widenRadii {
		if len(messages) >= enough {
			break
		}
		if r <= radius {
			continue
		}
		if messages, err = fetch(r); err != nil {
			return nearbyResult{}, err
		}
		radius = r
	}
	return nearbyResult{Messages: messages, Radius: radius}, nil
}
