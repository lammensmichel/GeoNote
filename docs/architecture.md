# Architecture GeoNote

## Vue d'ensemble

```
┌──────────────┐                    ┌──────────────┐
│  App Flutter  │ ◄── HTTP/JSON ──► │  API Go      │
│  (iOS/Android)│                   │  (chi router) │
│               │ ◄─ zone/version ─ │              │
└──────────────┘                    └──────┬───────┘
                                           │
                                    ┌──────┴───────┐
                                    │              │
                              ┌─────▼─────┐  ┌────▼────┐
                              │ PostgreSQL │  │  Redis  │
                              │ + PostGIS  │  │  cache  │
                              └───────────┘  └─────────┘
```

## Backend Go — Architecture en couches

```
cmd/server/main.go           → Point d'entree, injection de dependances
internal/
  config/                    → Chargement variables d'environnement
  model/                     → Structs (User, Message, Interaction, Request, Response)
  repository/                → Acces direct a PostgreSQL (queries SQL + PostGIS)
  service/                   → Logique metier (validation, tri, auth, cache)
  handler/                   → HTTP handlers (parsing request, serialisation response)
  middleware/                → Auth JWT, rate limiting, CORS
  cache/                     → Client Redis (get/set/invalidate)
  zonewatch/                 → Compteurs de changements par zone (Redis)
  geo/                       → Calculs geographiques (Haversine en Go, PostGIS en SQL)
```

### Flux d'une requete GET /messages/nearby

1. **Middleware** : CORS → RateLimit → Logger
2. **Handler** : parse query params (lat, lng, radius, sort)
3. **Service** : verifie le cache Redis
   - **Cache HIT** → retourne directement les messages serialises
   - **Cache MISS** → appelle le repository
4. **Repository** : execute `get_nearby_messages()` via PostGIS `ST_DWithin` (avec `widen=true`, de nouveau a 5 km puis 20 km tant qu'il y a moins de 5 messages)
5. **Service** : stocke le resultat dans Redis (TTL 10s), trie si necessaire
6. **Handler** : serialise la reponse JSON standard

### Flux d'un POST /messages

1. **Middleware** : Auth JWT → verifie le token
2. **Handler** : parse le body, valide (content, lat/lng, visibility)
3. **Service** :
   - Cree le message via le repository
   - **Invalide le cache Redis** (toutes les cles nearby:*)
   - **Incremente la version de la zone** (si le message est public et visible) → les appareils proches rechargent
4. **Handler** : retourne le message cree (201)

## PostGIS — Recherche spatiale

### Pourquoi PostGIS plutot que Haversine pur ?

| Critere | Haversine SQL | PostGIS ST_DWithin |
|---------|---------------|-------------------|
| Index spatial | Non (full scan) | Oui (GIST) |
| Performance 10k messages | ~200ms | ~2ms |
| Performance 1M messages | ~20s | ~5ms |
| Precision | Bonne | Excellente |
| Complexite | Simple | Requiert extension |

### Schema

```sql
-- Colonne geometrie auto-populee via trigger
ALTER TABLE messages ADD COLUMN geom GEOMETRY(Point, 4326);
CREATE INDEX idx_messages_geom ON messages USING GIST(geom);

-- Le trigger auto-peuple geom a partir de lat/lng
CREATE TRIGGER trg_messages_geom
BEFORE INSERT OR UPDATE OF latitude, longitude ON messages
FOR EACH ROW EXECUTE FUNCTION messages_set_geom();
```

### Requete de proximite

```sql
-- ST_DWithin utilise l'index GIST pour un filtrage ultra-rapide
SELECT *, ST_Distance(geom::geography, point::geography) AS distance
FROM messages
WHERE ST_DWithin(geom::geography, point::geography, radius_meters)
ORDER BY distance ASC
LIMIT 50;
```

## Redis — Strategie de cache

- **Cle** : `nearby:{lat:.3f}:{lng:.3f}:{radius}` (arrondi a ~111m)
- **TTL** : 10 secondes (configurable via `CACHE_TTL`)
- **Invalidation** : sur chaque CREATE/DELETE de message, toutes les cles `nearby:*` sont supprimees
- **Fallback** : si Redis est indisponible, le service fonctionne normalement (juste sans cache)

## Temps reel — version de zone (compatible Vercel)

Pas de WebSocket : Vercel ne garde pas de connexion ouverte, et diffuser chaque
message a tous les clients ne passe pas a l'echelle.

- La carte est decoupee en cases de 0,01° (~1 km). Chaque case a un compteur
  Redis `zv:<i>:<j>` (expire apres 48 h sans activite).
- Creer ou supprimer un message **public et visible** incremente le compteur de
  sa case. Un message prive ou une capsule pas encore revelee ne change rien.
- `GET /api/v1/zone/version?lat=&lng=&radius=` renvoie la somme des compteurs
  des cases qui couvrent la zone (un seul `MGET`, rayon max 1000 m).
- L'appli (`ZoneWatcher`) appelle cet endpoint toutes les 15 s quand elle est au
  premier plan, et recharge la carte seulement si la version a change.
- Le masquage automatique (3 signalements) incremente aussi la case.
- L'appli ne verifie que si l'onglet Carte est affiche et l'appli au premier plan
  (environ 4 commandes Redis par minute et par appareil actif).
- Sans Redis (dev), les compteurs sont en memoire (une seule instance).
- Limites connues : une capsule qui se revele a l'heure prevue, ou les messages
  d'un compte supprime, ne previennent pas les cartes ouvertes ; ils apparaissent
  (ou disparaissent) au prochain rechargement normal (deplacement, retour sur l'appli).

## Frontend Flutter — Architecture

```
lib/
  config/          → Configuration API + theme
  models/          → Data classes (User, Message)
  services/        → Communication API (HTTP), ZoneWatcher, Location
  providers/       → State management (ChangeNotifier + Provider)
  screens/         → Pages (Map, Login, Profile, Create)
  widgets/         → Composants reutilisables (MessageCard, MessagePopup)
```

### Marker Clustering

Le package `flutter_map_marker_cluster` regroupe les markers proches en clusters
avec un compteur. Les clusters s'eclatent au zoom pour reveler les markers individuels.

## Securite

- **JWT** pour l'authentification (expiration configurable, HMAC-SHA256)
- **bcrypt** pour le hashage des mots de passe (cost 10)
- **Rate limiting** par IP (100 req/min, in-memory)
- **Validation** des entrees (content 1-500, coordonnees, visibility enum)
- **Requetes parametrees** (pas d'injection SQL)
- **CORS** configurable
