# GeoNote API v1

Base URL: `http://localhost:8080/api/v1`

## Format de reponse

Toutes les reponses suivent ce format :

```json
{
  "success": true,
  "data": { ... },
  "error": null
}
```

En cas d'erreur :

```json
{
  "success": false,
  "data": null,
  "error": {
    "code": "VALIDATION_ERROR",
    "message": "Donnees invalides",
    "fields": {
      "content": "entre 1 et 500 caracteres"
    }
  }
}
```

## Authentification

Les routes protegees necessitent un header `Authorization: Bearer <token>`.
Le token est obtenu via `/auth/login` ou `/auth/register`.

## Endpoints

### Auth

#### POST /auth/register
```json
{ "username": "alice", "email": "alice@test.com", "password": "12345678",
  "accept_terms": true, "age_confirmed": true }
```
`accept_terms` (CGU + politique de confidentialite) et `age_confirmed` (16 ans ou plus) sont obligatoires : sinon 400 `VALIDATION_ERROR`. La date et la version des conditions (`model.TermsVersion`) sont enregistrees dans `users`.

Reponse 201 : `{ "token": "...", "user": { ... } }`

#### POST /auth/login
```json
{ "email": "alice@test.com", "password": "12345678" }
```
Reponse 200 : `{ "token": "...", "user": { ... } }`

Reponse 403 `ACCOUNT_BANNED` : compte banni par la moderation (#89). Donnee seulement apres un mot de passe correct ; meme reponse pour `POST /auth/firebase` avec un jeton Google valide.

#### GET /auth/me (Auth)
Reponse 200 : `{ "id": "...", "username": "...", "rules_accepted": false, ... }`

Chaque utilisateur renvoye (inscription, connexion, `/auth/me`) porte `rules_accepted` : vrai si la version en cours des « Regles de GeoNote » (`model.RulesVersion`) est acceptee.

#### POST /me/rules (Auth)
```json
{ "version": "2026-12" }
```
Enregistre l'acceptation des « Regles de GeoNote » (#88) : date et version dans `users` (migration 018). `version` = celle que l'appli a montree. Reponse 200 : `{ "rules_accepted": true, "rules_version": "2026-12" }`. Une autre version : 409 `RULES_OUTDATED` (l'appli doit montrer les nouvelles regles). Accepter deux fois la meme version garde la premiere date.

### Messages

#### GET /messages/nearby
Query params : `lat`, `lng`, `radius` (metres), `limit`, `sort` (distance|recent|popular), `hashtag`, `widen` (true|false, defaut false)

`radius` est plafonne a 1000 m. Avec `widen=true`, si moins de 5 messages sont trouves, le serveur
cherche a 5 km puis a 20 km. Le champ `radius` de la reponse est le rayon vraiment utilise.
`widen` est ignore avec `hashtag`.

Reponse 200 :
```json
{
  "messages": [ { "id": "...", "content": "...", "distance_meters": 150.5, ... } ],
  "count": 10,
  "center": { "lat": 48.85, "lng": 2.35 },
  "radius": 5000
}
```

#### POST /messages (Auth)
```json
{ "content": "Hello #paris", "latitude": 48.85, "longitude": 2.35, "visibility": "public" }
```
Reponse 201 : le message cree

Reponse 403 `RULES_NOT_ACCEPTED` : les « Regles de GeoNote » ne sont pas acceptees (`POST /me/rules`). Reponse 403 `ACCOUNT_BANNED` : compte banni (#89), meme avec une session ouverte avant le bannissement. Ces controles passent avant le delai entre deux notes : un refus ne l'use pas.

Reponse 422 (regles de GeoNote, #88 ; le texte de l'erreur ne dit jamais quel mot ou numero a bloque) :
- `CONTENT_NOT_ALLOWED` : insulte, menace ou haine (liste FR/NL/EN dans `backend/internal/moderation/words.go`), quelle que soit la visibilite ; une menace suivie d'un jeu ou d'un sport (« je vais te tuer a FIFA ») passe, sauf si une arme, un lieu ou « puis » se trouve n'importe ou dans la note ; « fdp » est refuse sauf a cote de « offert / inclus / gratuit / frais de port » ou d'un prix (« fdp offerts des 30 € ») ; « kys », « pute », « salaud », « sale noir(e)(s) » et « sale race » sont toujours refuses, quoi qui suive (« pull sale noir de boue » aussi)
- `CONTACT_NOT_ALLOWED` : numero de telephone ou adresse e-mail dans une note publique

#### DELETE /messages/:id (Auth, owner)
Reponse 200 : `{ "message": "Message supprime" }`

### Interactions

#### POST /messages/:id/like (Auth)
Toggle like. Reponse 200 : `{ "liked": true, "likes_count": 6 }`

#### GET /messages/:id/comments
Reponse 200 : `{ "comments": [ ... ], "count": 3 }`

#### POST /messages/:id/comments (Auth)
```json
{ "content": "Super message !" }
```
Reponse 201 : le commentaire cree

Reponse 403 `RULES_NOT_ACCEPTED` et 422 : memes codes que `POST /messages` ; un commentaire est toujours controle pour les numeros et adresses e-mail (tous ceux qui voient la note le lisent).

### Users

#### GET /users/:id/messages
Auth facultative. L'auteur connecte voit tous ses messages (prives, expires,
masques, capsules pas encore revelees). Tout autre visiteur ne voit que les
messages publics, non masques, non expires et deja reveles ; le texte des
messages mystere qu'il n'a pas deverrouilles est remplace par `???`.

Reponse 200 : `{ "messages": [ ... ], "count": 5 }`

### Liste d'attente (site public)

#### POST /waitlist
Public. Limite par IP : 10 inscriptions d'affilee puis 1 toutes les 30 s
(429 `SPAM_LIMIT`). Le site doit etre dans `CORS_ALLOWED_ORIGINS`.

Body : `{ "email", "city", "locale": "fr|nl|en" (defaut fr), "accept_privacy": true, "website": "" }`
- `website` est un champ piege, cache aux humains : s'il est rempli, la
  reponse est la meme mais rien n'est enregistre.
- E-mail mis en minuscules ; ville 1 a 80 caracteres.

Reponse 202 : `{ "joined": true }`, que l'adresse soit nouvelle ou deja
inscrite (on ne revele pas qui est sur la liste ; une adresse deja inscrite
n'est pas modifiee). 400 `VALIDATION_ERROR` avec `fields` sinon.
Stockage : table `beta_signups` (ville, langue, date et version du
consentement). La suppression d'un compte efface la ligne de meme e-mail.

#### GET ou POST /waitlist/unsubscribe?t=<id>&lang=fr|nl|en
Public, sans connexion (#109). Lien de desinscription en un clic de l'e-mail
de lancement, construit par `go run ./cmd/waitlist links` : `t` est l'id de
la ligne de `beta_signups` (UUID v4 aleatoire, jamais envoye par l'API). Le
lien efface la ligne tout de suite ; POST sert au bouton « Se desinscrire »
des messageries (`List-Unsubscribe-Post`, RFC 8058). Fonctionne meme sans
`SITE_ENABLED`.

Reponse 200 : petite page HTML FR/NL/EN (`lang`, sinon `Accept-Language`),
la meme que le lien soit valide, deja utilise ou invente (on ne revele pas
qui est sur la liste, l'adresse n'est jamais affichee). 500 : page « reessayez
ou ecrivez-nous ». En-tetes : `Cache-Control: no-store`,
`Referrer-Policy: no-referrer`, `X-Robots-Tag: noindex`, CSP sans script ni
style.

### Admin (jeton `ADMIN_STATS_TOKEN`, sinon 404)

| Méthode | Chemin | Description |
|---|---|---|
| GET | `/admin/stats` | Compteurs internes (#34) |
| GET | `/admin/reports` | Notes signalées pas encore traitées (#89), au plus 100 : `message_id`, `content` (texte réel, même mystère), `message_type`, `visibility`, `hidden`, `created_at`, `expires_at`, `author_id`, `author_username`, `reports`, `reasons` (nombre par raison), `descriptions` (5 dernières), `last_report_at`, `urgent`. Urgentes en tête : un signalement `harassment` ou un texte que le filtre refuse. Jamais d'e-mail, de position ni de qui a signalé |
| POST | `/admin/reports/{id}` | `{"action":"keep"\|"hide"\|"delete"\|"ban"}` : garder (la note revient), masquer, effacer, ou bannir l'auteur (`ban` : `users.banned_at`, connexion et publication refusées avec 403 `ACCOUNT_BANNED`, toutes ses notes masquées, les signalements sur ses notes traités ; 409 `OFFICIAL_ACCOUNT` pour le compte GeoNote ; lever un bannissement se fait en SQL). `keep` et `hide` marquent ses signalements traités ; `keep` d'une note dont l'auteur est banni = 409 `AUTHOR_BANNED`. 404 `NOT_FOUND` si la note n'existe plus, 400 si l'action est inconnue, 409 `CAMPAIGN_EXISTS` pour `delete` d'une note sponsorisée (l'effacer supprimerait la campagne : la masquer). Une note sponsorisée masquée peut encore être servie comme publicité jusqu'à 1 min (liste des campagnes en mémoire) |

Le masquage automatique (3 signalements) ne compte que les signalements non traités : une note gardée n'est masquée à nouveau qu'après 3 nouveaux signalements, de personnes qui ne l'avaient pas encore signalée (un signalement par personne et par note).

### Health

#### GET /health
Reponse 200 : `{ "success": true, "data": { "status": "ok", "db": "connected", "schema": "a_jour" } }`

`schema` (ticket #80) : `a_jour` si toutes les migrations incluses dans l'API
sont enregistrees dans `schema_migrations` (sans `002_seed_data`),
`en_attente` si une manque (ou pas de table `schema_migrations`), `inconnu`
si la lecture echoue. Ne change jamais le code 200 ; 503 `DB_DOWN` seulement
si la base est injoignable. Detail : `docs/migrations.md`.
