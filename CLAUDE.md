# GeoNote — Architecture & Features

## Stack
- **Backend**: Go (chi router) + PostgreSQL/PostGIS + Redis (zone versions for realtime, no WebSocket)
- **Frontend**: Flutter (web + mobile) with flutter_map
- **Infra**: Docker Compose (db, redis, api)

## Agents & feedback rule (Michel, 14/12/2026)
- Michel does not give feedback on agents' work. The **directeur** agent (also called « agent CRO ») reviews deliverables and PRs and gives the feedback (« Retour du directeur », « Décision du directeur »); other agents follow it and never wait for Michel.
- Only actions Michel alone can do (spending, creating accounts, legal commitments, sending or publishing outside) stay with him, listed in the journal (#1).
- In a case of force majeure only (production down or data lost, security flaw or personal-data leak, immediate legal or financial risk, a blocker only Michel can lift that would miss a plan date), the directeur sends Michel one short e-mail. No other agent e-mails him.

## Project Structure
```
backend/
  cmd/server/main.go          — Entry point, routes, DI
  cmd/seedcontent/            — Starter-content CSV import as the official account (docs/contenu-depart.md)
  internal/
    config/                    — Env config loader
    model/                     — Domain models (Message, Interaction, etc.)
    repository/                — DB queries (pgx)
    service/                   — Business logic, caching, gamification
    handler/                   — HTTP handlers (REST API)
    middleware/                — Auth, OptionalAuth, RateLimit, AntiSpam
    cache/                     — Redis cache (grid-based keys)
    zonewatch/                 — Per-cell change counters (replaces WebSocket)
    site/                      — Public landing page FR/NL/EN (embedded static files)
  migrations/                  — SQL migrations (Docker init in dev; scripts/migrate.sh elsewhere; production: workflow migrate-prod on merge to main, additive only — scripts/check-additive.sh; fallback: the production API (never a preview) applies missing additive ones at startup, same advisory lock as migrate.sh — internal/dbmigrate, embedded via migrations/embed.go, AUTO_MIGRATE=0 turns it off)
docker/
  docker-compose.yml           — PostGIS + Redis + API (port 3001)
mobile/
  lib/
    config/                    — API config, theme
    models/                    — Dart models (Message, User)
    providers/                 — State management (ChangeNotifier)
    screens/                   — Map, Feed, Leaderboard, Profile, Login
    services/                  — API client, Location, ZoneWatcher
    widgets/                   — CreateSheet, MessagePopup, MessageCard
    providers/                 — MessagesProvider, EventsProvider, AuthProvider
```

## Database Schema
- **messages**: id, user_id, content, location (geometry Point 4326), visibility, hashtags, message_type, expires_at, mystery_radius, scheduled_at, unlocks_count, likes_count, comments_count
- **interactions**: id, message_id, user_id, type (like/comment), content
- **message_unlocks**: message_id, user_id (mystery unlock tracking)
- **user_streaks**: user_id, current_streak, max_streak, total_posts, total_zones, total_unlocks
- **user_badges**: user_id, badge_type, earned_at
- **users.role**: `user` (default) or `official` (the GeoNote account posting starter content; set only in SQL, never via the API). Official messages are left out of leaderboard and event detection (migration 014)
- **messages.teaser**: optional mystery hint (≤120 chars) shown before unlock; filled by `cmd/seedcontent`, not yet exposed by the API. Imported starter messages never expire (`expires_at` NULL, all types; exception to the 24h rule)
- **advertisers** (shop name, contact, optional VAT) and **sponsored_campaigns** (advertiser_id, message_id, radius_meters 50–20 000, starts_at, ends_at, status `draft`/`pending_review`/`active`/`ended`, amount_cents) — migration 015, ticket #6. Campaigns are created in SQL for now (admin endpoints to come)
- Every table linked to `users` uses `ON DELETE CASCADE` (account deletion relies on it — keep it for new tables)

## API Endpoints
### Public
- `GET /` → 302 `/fr/`, `/nl/` or `/en/` (Accept-Language); `/{lang}/` landing page + waitlist form, `/assets/*` — `internal/site`, plain static files embedded in the API binary (same origin as `/api/v1`, so no CORS; own CSP `'self'` only, no inline script/style, no external resource). Served only if `SITE_ENABLED` (default on locally, off when deployed until the legal pages are online). The 3 pages are kept aligned by `site_test.go`
- `GET /api/v1/health` — `data: {"status":"ok","db":"connected","schema":…}` ; `schema` = `a_jour` / `en_attente` / `inconnu` (`dbmigrate.Checker`: one read of `schema_migrations` vs the embedded migrations, `a_jour` kept 30 s per instance, no table name or error in the answer; never changes the 200), to check production migrations without the Vercel logs (#80)
- `POST /api/v1/auth/register` (requires `accept_terms` + `age_confirmed` = 16+, stored with `terms_version`) / `POST /api/v1/auth/login`
- `POST /api/v1/auth/firebase` — « Continuer avec Google » : the app signs in with Firebase Auth (`lib/services/external_sign_in.dart`, web = `signInWithPopup`) and sends `{"id_token", "accept_terms", "age_confirmed"}`; the API verifies the token itself (`internal/firebaseauth`, RS256 + Google keys, `FIREBASE_PROJECT_ID`; unset = 503), finds the account by `users.firebase_uid`, else links the same email **only if `email_verified`** (erasing its password and setting `auth_provider`: the email of password accounts was never verified, so a squatter loses access), else creates it (consent required, `CONSENT_REQUIRED` → app asks, username from name/email, empty `password_hash` = password login refused). Same response as login
- `GET /api/v1/messages/nearby?lat=&lng=&radius=&limit=&sort=&hashtag=&widen=` (OptionalAuth) — `widen=true`: fewer than 5 notes in `radius` → the server tries 5 km, then 20 km (`service/nearby_widen.go`; ignored with `hashtag`); the response `radius` is the one really used. Each message has `is_sponsored` (+ `advertiser_name`, `campaign_id` when true): at most 1 sponsored per 8 items (one after each 7 ordinary notes, none below 7), only active campaigns whose zone contains the caller, only public visible standard notes; with `hashtag` no ad and the notes of running campaigns are removed; ads come on top of `limit` (≤ 57 items). Added after the grid cache (Redis never holds an ad); active campaigns cached 1 min per instance in memory, read by one request at a time, retried 10 s after an error (`service/sponsored.go`); a note under an active campaign never shows unlabeled
- `GET /api/v1/heatmap?lat=&lng=&radius=` (OptionalAuth)
- `GET /api/v1/leaderboard?lat=&lng=&radius=` (OptionalAuth)
- `GET /api/v1/events?lat=&lng=&radius=` (OptionalAuth)
- `GET /api/v1/zone/version?lat=&lng=&radius=` — sum of per-cell counters; app polls every 15s in foreground and reloads only on change
- `GET /api/v1/users/{id}/messages` (OptionalAuth) — the author sees all their messages; anyone else only public, not hidden, not expired, revealed ones, mystery text masked
- `GET /api/v1/users/{id}/profile`
- `POST /api/v1/waitlist` — public site waitlist `{"email","city","locale","accept_privacy","website"(honeypot)}` → `beta_signups`; always 202 (never reveals who is listed), per-IP limit (`waitlistRate`/`waitlistBurst` in `cmd/server/limiters.go`)
- `GET /api/v1/messages/{id}` (OptionalAuth) — one note for shared links (#66): `{"message": …}`, same visibility rule as the comments (`MessageRepo.GetVisible`), else 404 whatever the reason (deleted, expired, private, hidden, capsule not revealed, bad id). Mystery text and hashtags masked until opened; a note of a running campaign carries `is_sponsored`. One indexed query, no cache
- `GET /api/v1/messages/{id}/comments` (OptionalAuth) — 404 unless the caller may see the message (same rule as `/users/{id}/messages`: the author sees all, others only public, not hidden, not expired, revealed). Like, react, comment and report use the same check (`InteractionRepo.CanSeeMessage`)

### Authenticated
- `GET /api/v1/auth/me`
- `GET /api/v1/me/profile` — streak + badges
- `DELETE /api/v1/me` — delete own account + all data (body `{"password"}`, or `{"id_token"}` for an account without password: Firebase token whose `sub` = the account's `firebase_uid`, Google sign-in < 5 min old; GDPR). Users expose `auth_provider` (`email` / `google.com`): the app picks the confirmation from it
- `POST /api/v1/messages` — create (AntiSpam: 30s cooldown)
- `DELETE /api/v1/messages/{id}`
- `POST /api/v1/messages/{id}/unlock` — mystery unlock (sends lat/lng)
- `POST /api/v1/messages/{id}/like`
- `POST /api/v1/messages/{id}/comments`
- `DELETE /api/v1/comments/{commentId}`

## 5 Viral Features

### 1. Ephemeral Messages (24h)
- Standard messages auto-expire after 24h (`expires_at = NOW() + 24h`)
- SQL function filters: `WHERE expires_at IS NULL OR expires_at > NOW()`
- Creates FOMO — users check daily what's near them
- **Flutter**: red countdown badge on map markers, "Expire Xh" badge on cards/popup

### 2. Mystery Messages (geo-locked)
- `message_type = 'mystery'`, content shows "???" until unlocked
- Must physically go within `mystery_radius` (default 50m) to read
- `POST /messages/{id}/unlock` checks distance via PostGIS; too far = text and hashtags masked in the answer (`maskMysteries`), except for the author and those who already opened it
- `message_unlocks` table tracks who unlocked
- Badges: mystery_hunter_5, mystery_hunter_25
- **Flutter**: purple markers with "?" badge, lock UI in popup with "Tenter de deverrouiller" button, unlock count display

### 3. Time Capsules (scheduled reveal)
- `message_type = 'capsule'` with `scheduled_at` timestamp
- Hidden until scheduled time: `WHERE scheduled_at IS NULL OR scheduled_at <= NOW()`
- Expires 24h after reveal
- **Flutter**: purple markers with clock icon, date+time picker in create sheet, "Capsule" badge on cards

### 4. Heatmap (zone activity)
- `GET /heatmap` returns grid-aggregated points (3 decimal precision ~111m)
- SQL function: `get_heatmap(lat, lng, radius)` groups by rounded coords; counts only public, not hidden, not expired, revealed messages (migration 013)
- Shows where activity is happening in real-time
- **Flutter**: toggle button on map (thermostat icon), CircleLayer with orange intensity circles

### 5. Streaks, Badges & Leaderboard
- **Streaks**: consecutive posting days (auto-computed on each post)
- **Badges**: first_post, explorer_5/10/25, streak_3/7/30, mystery_hunter_5/25, capsule_creator
- **Leaderboard**: `GET /leaderboard` — local rankings (30-day window), score = posts*10 + likes*5; counts only public, not hidden, revealed messages (expired ones still count); the official account is never ranked
- `user_streaks` and `user_badges` tables
- **Flutter**: gamified profile (streak bar, badge chips), dedicated leaderboard tab with medals

### 6. Event Detection (bonus)
- Auto-detects clusters of posts at same location = live event
- SQL function `detect_events(lat, lng, radius)`: groups messages from last 2h by grid cell (~111m)
- Threshold: >= 3 messages from >= 2 distinct users (public, not hidden, not expired, revealed only, not from the official account; each message counted once)
- Returns: grid coords, message count, user count, top hashtags
- `GET /api/v1/events?lat=&lng=&radius=` (OptionalAuth, radius max 10km)
- **Flutter**: red fire markers on map, tap for event details popup (messages, users, hashtags)
- Use cases: concerts, police, sports, protests, accidents

## Flutter UI
- **4 tabs**: Carte (map), Feed (list), Classement (leaderboard), Profil (gamified)
- **Map markers**: type-based colors (green=standard, purple=mystery, purple=capsule, red=event)
- **Badges**: countdown (ephemeral), lock (mystery), fire (events)
- **Heatmap**: toggle overlay with orange intensity circles
- **Create sheet**: 3 message types (Standard/Mystere/Capsule), visibility selector, date picker for capsules

## Performance
- PostGIS `location geometry(Point, 4326)` with GIST index
- Bounding box pre-filter (`ST_MakeEnvelope`) before `ST_DWithin`
- Grid-based Redis cache (`grid:lat3:lng3:radius:uid`, uid = full user id in lowercase, or `anon`; widened searches: `grid:widen:…`)
- Token bucket rate limiter (10 req/s, burst 20) per client IP
- Anti-spam: 1 message per cooldown per user (`postCooldown` in `cmd/server/limiters.go`, currently 5s)
- Rate limiter + anti-spam state lives in Redis (`internal/ratelimit`), shared across instances; falls back to in-memory for 10s if Redis errors
- Redis config: `REDIS_URL` (e.g. Upstash `rediss://…`) wins over `REDIS_ADDR`/`REDIS_PASSWORD`/`REDIS_DB`; empty `REDIS_URL` falls back to `KV_URL` (Vercel/Upstash name). Deployed mode with no URL and a local `REDIS_ADDR` = Redis disabled (`REDIS_URL/KV_URL absente` in logs). Ops guide: `docs/deploiement.md`
- Client IP: only the header named in `TRUSTED_IP_HEADER` is trusted (e.g. `X-Real-IP` on Vercel); empty = connection address
- Vercel: `backend/vercel.json` (`"framework": "go"`, Root Directory `backend`, entry `cmd/server/main.go`, listens on `PORT`)
- Deployed mode (`VERCEL` set or `APP_ENV=production`): startup refuses dev `JWT_SECRET`/`DATABASE_URL` and CORS wildcards; CORS origins come only from `CORS_ALLOWED_ORIGINS` (empty = no browser origin, see `middleware.CORS`); pgx pool size `DB_MAX_CONNS` (default 10 local, 5 deployed). Set `APP_ENV=production` on Vercel too
- Realtime = zone versions (`internal/zonewatch`): 0.01° cells, Redis `zv:i:j` (48h TTL); only public, revealed messages bump a cell (create/delete) — never broadcast message content
- Requested radius capped at 1000m (only `widen` goes further, up to 20 km), limit capped at 50
- Ranked sort: 40% distance (relative to the radius used) + 30% likes(log) + 30% recency(6h half-life)
- Flutter: « Partager » (public notes only) sends `<APP_URL>/n/{id}` (`lib/services/share_link.dart`, `--dart-define=APP_URL`, default the current Vercel address); a mystery never sends its text. The web app opened on `/n/{id}` enters guest mode if needed, centers the map on the note and shows its card (`GET /messages/{id}`), else « Cette note a disparu ». Vercel rewrites every path to `index.html`
- Flutter: smart reload (>100m moved AND >5s elapsed); the map and « Autour » each keep their own list and center (`NearbyNotes` in `messages_provider.dart`)

## Dev Credentials
| Email | Password |
|---|---|
| alice@test.com | password123 |
| bob@test.com | password123 |
| charlie@test.com | password123 |
| diana@test.com | password123 |

## Commands
```bash
# Start backend
cd docker && docker compose up -d --build

# Start frontend
cd mobile && flutter run -d chrome --web-port=8080

# Apply new SQL migrations (see docs/migrations.md). Production: automatic after merge
# (workflow migrate-prod, secret PROD_DATABASE_URL); non-additive ones stay manual
make migrate

# Import starter content as the official account (dry run; add -apply to write, it asks first; -yes skips the question)
cd backend && go run ./cmd/seedcontent -author GeoNote ../docs/marketing/contenu-depart/*.csv

# Backend API at http://localhost:3001
# Frontend at http://localhost:8080
```
