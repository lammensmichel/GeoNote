# Mise en ligne — guide pas à pas

Pour Michel. Le projet Vercel `geo-note` existe déjà : il est relié au dépôt,
avec le dossier racine `backend` et le preset Go (`backend/vercel.json`).
Neon et Upstash sont ajoutés dans l'onglet Storage.

> Ne colle jamais une URL de base de données, un mot de passe ou une clé dans
> un ticket, un commit ou un message. Ces valeurs restent dans Vercel.

## 1. Vérifier les variables d'environnement (2 min)

Vercel → projet `geo-note` → *Settings* → *Environment Variables*.

| Variable | Valeur | Qui la pose |
|---|---|---|
| `APP_ENV` | `production` | toi (déjà fait) |
| `JWT_SECRET` | 48 caractères aléatoires (`openssl rand -base64 48`) | toi (déjà fait) |
| `TRUSTED_IP_HEADER` | `X-Real-IP` | toi (déjà fait) |
| `DATABASE_URL` | URL Neon **avec pooler** (hôte en `-pooler`) | Neon, automatiquement |
| `DATABASE_URL_UNPOOLED` | URL Neon directe (sert uniquement aux migrations) | Neon, automatiquement |
| `REDIS_URL` ou `KV_URL` | URL `rediss://…` d'Upstash | Upstash, automatiquement |
| `DB_MAX_CONNS` | facultatif (5 par défaut en production) | — |
| `CORS_ALLOWED_ORIGINS` | domaine de l'appli web, plus tard (#24) | toi |

L'API accepte `REDIS_URL` ou, à défaut, `KV_URL`. Si aucune des deux n'existe
mais que tu vois `KV_REST_API_URL`, l'intégration n'a pas donné d'URL `rediss://`.
Dans la console Upstash, copie l'URL « Redis » (TCP, commence par `rediss://`)
et crée la variable `REDIS_URL`.

Après tout changement de variable : *Deployments* → dernier déploiement → *Redeploy*.

## 2. Créer les tables sur Neon (5 min, une seule fois)

Il faut `psql` (Mac : `brew install libpq && brew link --force libpq`).
Le script marche avec le bash d'origine du Mac.

Dans un terminal, à la racine du dépôt (à jour avec `git pull`) :

```bash
DATABASE_URL='<valeur de DATABASE_URL_UNPOOLED>' make migrate-status   # ce qui va être fait
DATABASE_URL='<valeur de DATABASE_URL_UNPOOLED>' make migrate          # tape « oui » pour confirmer
```

Mets l'URL devant la commande, ne l'exporte pas. Ensuite, efface ces lignes
de l'historique du terminal (elles contiennent le mot de passe de la base). Le script doit finir par
« PostGIS est actif ». Les données de test (`--seed`) ne sont **jamais**
chargées en production.

À refaire après chaque fusion qui ajoute un fichier dans `backend/migrations/`
(le journal #1 le signale).

## 3. Vérifier que l'API tourne (1 min)

Remplace `<url>` par l'adresse du projet (ex. `geo-note.vercel.app`) :

```bash
curl https://<url>/api/v1/health
curl "https://<url>/api/v1/zone/version?lat=50.8467&lng=4.3525"
```

- `health` doit répondre OK.
- `zone/version` doit renvoyer `{"success":true,"data":{"version":<nombre>}}` (0 sur une base neuve).

Dans Vercel → *Logs*, au démarrage :

| Message | Sens |
|---|---|
| `connecte a PostgreSQL + PostGIS (pool max 5)` | base OK |
| `[cache] connecte a Redis …` | Redis OK |
| `[cache] REDIS_URL/KV_URL absente, Redis desactive` | ni `REDIS_URL` ni `KV_URL` : voir l'étape 1 |
| `[cache] REDIS_URL/KV_URL invalide, Redis desactive` | la variable existe mais n'est pas une URL `rediss://…` |
| `configuration invalide:` puis `JWT_SECRET absent ou trop faible …` | secret absent ou trop court |
| `configuration invalide:` puis `DATABASE_URL absente (URL Neon attendue)` | Neon pas relié au projet |
| `ping DB echoue` | URL Neon fausse, ou base en veille trop longtemps (relancer) |

## 4. Brancher l'appli sur l'API en ligne

L'adresse de l'API se choisit à la compilation :

```bash
cd mobile
flutter build web --dart-define=API_BASE_URL=https://<url>/api/v1
```

Sans `--dart-define`, l'appli vise l'API locale (Docker). Le déploiement
automatique de la version web est la dernière case de #2.

## 5. Avant la première vente

- Passer Vercel en **Pro** : l'offre Hobby est réservée à un usage non commercial.
- Publier les CGU et la politique de confidentialité (#4).
- Firebase (notifications push) : ticket #12.
