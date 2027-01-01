# Production — guide d'exploitation

Pour le propriétaire du projet. GeoNote est **déjà en ligne** (29-30/11/2026) :

| Partie | Projet Vercel | Adresse |
|---|---|---|
| API Go | `geo-note` (racine `backend`, preset Go) | https://geo-note-pi.vercel.app |
| Appli web Flutter | `geonote-web` (racine `mobile`) | https://geonote-web-nine.vercel.app |

Neon (PostGIS) et Upstash (Redis) sont reliés au projet `geo-note` dans
l'onglet *Storage*. Les migrations 001 à 010 sont appliquées sur Neon
(sauf 002, données de test, jamais chargée en production).

Ce guide sert à appliquer les **prochaines migrations**, **vérifier** que
l'API va bien, **passer au domaine** définitif (#24) et savoir ce que
couvrent les **sauvegardes**.

> Ne colle jamais une URL de base de données, un mot de passe ou une clé dans
> un ticket, un commit ou un message. Ces valeurs restent dans Vercel.

## 1. Après chaque fusion qui ajoute une migration

Règle (#2) : toute PR qui ajoute un fichier dans `backend/migrations/` le
signale en tête de sa description, et le journal (#1) le rappelle.
**`make migrate` est lancé juste après la fusion**, avant que les nouvelles
fonctions de l'API soient utilisées.

Depuis #72, l'API de production applique aussi elle-même, au démarrage, les
migrations **additives** qui manquent (jamais sur une preview). Le journal
Vercel le montre (tableau du §2) ; `make migrate-status` doit ensuite tout
montrer « applique ». Une migration refusée reste à faire à la main ici
(détails : `docs/migrations.md`).

Il faut `psql` (Mac : `brew install libpq && brew link --force libpq`).
Le script marche avec le bash d'origine du Mac.

Dans un terminal, à la racine du dépôt (à jour avec `git pull`) :

```bash
DATABASE_URL='<valeur de DATABASE_URL_UNPOOLED>' make migrate-status   # ce qui va être fait
DATABASE_URL='<valeur de DATABASE_URL_UNPOOLED>' make migrate          # tape « oui » pour confirmer
```

- `DATABASE_URL_UNPOOLED` se copie dans Vercel → `geo-note` → *Settings* →
  *Environment Variables* (connexion directe, sans pooler).
- Mets l'URL devant la commande, ne l'exporte pas. Ensuite, efface ces lignes
  de l'historique du terminal (elles contiennent le mot de passe de la base).
- Le script n'applique que ce qui manque et finit par « PostGIS est actif ».
- Les données de test (`--seed`) ne sont **jamais** chargées en production.

Détails et règles des migrations : `docs/migrations.md`.

## 2. Vérifier que l'API tourne (1 min)

```bash
curl https://geo-note-pi.vercel.app/api/v1/health
curl "https://geo-note-pi.vercel.app/api/v1/zone/version?lat=50.8467&lng=4.3525"
```

- `health` doit répondre avec `db: connected` et `schema: a_jour` (toutes les
  migrations sont faites ; `en_attente` ou `inconnu` : voir
  `docs/migrations.md`).
- `zone/version` doit renvoyer `{"success":true,"data":{"version":<nombre>}}`.

Statistiques internes (#34), si `ADMIN_STATS_TOKEN` est posé (§3) :

```bash
curl -H "Authorization: Bearer $ADMIN_STATS_TOKEN" https://geo-note-pi.vercel.app/api/v1/admin/stats
```

Réponse : `inscrits` (sans le compte officiel), `actifs_7j` (note,
commentaire, like, réaction ou mystère ouvert sur 7 jours), `messages_visibles`
(visibles maintenant), `messages_7j` (publiées sur 7 jours, les notes expirant
en 24 h), `messages_officiels`, `liste_attente`. Aucun annonceur ni montant.
Sans jeton, ou jeton faux : 404. Une seule requête `COUNT`, pas de cache.

Signalements à traiter (#89), même jeton :

```bash
curl -H "Authorization: Bearer $ADMIN_STATS_TOKEN" https://geo-note-pi.vercel.app/api/v1/admin/reports
curl -X POST -H "Authorization: Bearer $ADMIN_STATS_TOKEN" -d '{"action":"hide"}' \
  https://geo-note-pi.vercel.app/api/v1/admin/reports/<id de la note>
```

La liste montre les notes avec des signalements non traités, les urgentes en
tête (« harassment », ou texte que le filtre de mots refuse). `action` :
`keep` (la note revient, signalements traités), `hide` (masquée, signalements
traités) ou `delete` (effacée avec ses interactions et signalements ; refusé, 409, pour une note sponsorisée : la masquer).

Dans Vercel → `geo-note` → *Logs*, au démarrage :

| Message | Sens |
|---|---|
| `connecte a PostgreSQL + PostGIS (pool max 5)` | base OK |
| `[cache] connecte a Redis …` | Redis OK |
| `[cache] REDIS_URL/KV_URL absente, Redis desactive` | ni `REDIS_URL` ni `KV_URL` : voir plus bas |
| `[cache] REDIS_URL/KV_URL invalide, Redis desactive` | la variable existe mais n'est pas une URL `redis://…` ou `rediss://…` |
| `[cache] Redis indisponible (<hôte>), cache desactive: …` | URL correcte mais Upstash ne répond pas (mot de passe, base supprimée) |
| `configuration invalide:` puis `JWT_SECRET absent ou trop faible …` | secret absent ou trop court |
| `configuration invalide:` puis `DATABASE_URL absente (URL Neon attendue)` | Neon plus relié au projet |
| `connexion DB impossible: DATABASE_URL invalide` | `DATABASE_URL` mal copiée |
| `ping DB echoue` | URL Neon fausse, ou base en veille trop longtemps (relancer) |
| `[migrations] appliquee : 011_…` | migration manquante appliquée au démarrage (#72) |
| `[migrations] refusee : NNN_… : DELETE` puis `rien de plus n'est applique` | migration non additive : rien n'est fait, à appliquer à la main (`docs/migrations.md`) |
| `[migrations] rien de plus n'est applique : … --baseline …` | la base n'a aucune migration enregistrée : baseline à la main |
| `[migrations] rien de plus n'est applique : NNN_… a echoue … (SQLSTATE …)` | erreur SQL : rien n'est gardé de cette migration, nouvel essai au démarrage suivant ; voir le code (`55P03` = table occupée) |

**Redis** : l'API lit `REDIS_URL` ou, à défaut, `KV_URL` (nom donné par
certaines versions de l'intégration Upstash). Sans les deux, l'API tourne sans
Redis : le temps réel et l'anti-abus ne sont plus partagés entre instances
(la ligne `[cache] Redis non configure, cache desactive` suit alors l'erreur).
Si tu ne vois que `KV_REST_API_URL`, copie dans la console Upstash l'URL
« Redis » (TCP, commence par `rediss://`) et crée la variable `REDIS_URL`.

Redis sur la même machine que l'API (hors Vercel, par ex. un serveur avec
`APP_ENV=production`) : en production, l'API ignore exprès un `REDIS_ADDR`
local (`localhost`, `127.0.0.1` ou `::1`, valeur de développement) et affiche
`REDIS_URL/KV_URL absente`. Pour utiliser ce Redis local, mets
`REDIS_URL=redis://127.0.0.1:6379` (avec le mot de passe s'il y en a un :
`redis://:<mot de passe>@127.0.0.1:6379`).

Après tout changement de variable : *Deployments* → dernier déploiement → *Redeploy*.

## 3. Variables d'environnement

Projet `geo-note` (API) :

| Variable | Valeur |
|---|---|
| `APP_ENV` | `production` |
| `JWT_SECRET` | 48 caractères aléatoires (`openssl rand -base64 48`) |
| `TRUSTED_IP_HEADER` | `X-Real-IP` |
| `FIREBASE_PROJECT_ID` | identifiant du projet Firebase (« Continuer avec Google ») |
| `DATABASE_URL` / `DATABASE_URL_UNPOOLED` | posées par Neon |
| `REDIS_URL` ou `KV_URL` | posée par Upstash |
| `CORS_ALLOWED_ORIGINS` | adresse(s) exacte(s) de l'appli web (`https://…`), séparées par des virgules |
| `DB_MAX_CONNS` | facultatif (5 par défaut en production) |
| `AUTO_PURGE` | facultatif : `0` coupe l'effacement des messages expirés lancé par l'API (actif par défaut en production seulement, jamais sur une preview, §6). Ne jamais poser `1` sur *All Environments* (même raison que `AUTO_MIGRATE`) |
| `AUTO_MIGRATE` | facultatif : `0` coupe les migrations au démarrage (actives par défaut en production seulement, jamais sur une preview). **Ne jamais poser `1`** : sur *All Environments*, il les activerait aussi sur les previews, avec du code pas encore relu, sur la base de production |
| `ADMIN_STATS_TOKEN` | facultatif : jeton des statistiques internes (`GET /api/v1/admin/stats`, #34), au moins 32 caractères (`openssl rand -hex 32`), environnement *Production* seulement. Absent ou trop court = la route répond 404. Ne jamais le copier dans le dépôt, un ticket ou un commentaire |
| `SITE_ENABLED` | `1` pour servir la page d'accueil publique sur `/` (absent = désactivée en production). **À ne mettre qu'une fois la politique de confidentialité et les CGU publiées en ligne** (#4, #48) : la page collecte des e-mails et renvoie vers `/{fr,nl,en}/privacy` et `/{fr,nl,en}/terms`, routes encore à ajouter dans `backend/internal/site`. |

Projet `geonote-web` (appli) : `API_URL` = adresse de l'API suivie de
`/api/v1`. L'appli la lit à la compilation (`--dart-define=API_URL=…`, voir
`mobile/scripts/vercel-build.sh`). Sur Vercel, sans `API_URL`, le script vise
`https://geo-note-pi.vercel.app/api/v1` ; un `flutter build` lancé à la main
sans `--dart-define` vise l'API locale (Docker).

`FIREBASE_AUTH_DOMAIN` doit valoir le domaine de l'appli elle-même
(aujourd'hui `geonote-web-nine.vercel.app`) pour que « Continuer avec Google »
marche dans Firefox et Safari. **À vérifier dans Vercel** : sans cette
variable, le script prend `geonote-b77a6.firebaseapp.com`, et la connexion
Google peut échouer dans ces navigateurs.

## 4. Passage au domaine définitif (#24)

Quand le domaine est acheté (dépense : décision du propriétaire) :

1. Vercel → `geonote-web` → *Settings* → *Domains* : ajouter le domaine de
   l'appli (par ex. `app.<domaine>`) et suivre les instructions DNS.
2. Vercel → `geo-note` → *Domains* : ajouter le domaine de l'API (par ex.
   `api.<domaine>`). La page d'accueil étant servie par l'API, le domaine
   nu (`<domaine>` et `www.<domaine>`) s'ajoute au même projet.
3. `geo-note` : ajouter l'adresse de l'appli à `CORS_ALLOWED_ORIGINS`
   (garder l'ancienne le temps de la transition), puis *Redeploy*.
4. `geonote-web` : mettre `API_URL=https://api.<domaine>/api/v1`,
   `APP_URL=https://app.<domaine>` (adresse des liens « Partager ») et
   `FIREBASE_AUTH_DOMAIN=app.<domaine>` (la connexion Google passe par le
   domaine de l'appli, voir les redirections de `mobile/vercel.json`), puis *Redeploy*.
5. « Continuer avec Google », sinon la connexion est refusée :
   - Firebase → *Authentication* → *Settings* → *Authorized domains* :
     ajouter `app.<domaine>` ;
   - Google Cloud → *APIs & Services* → *Credentials* → client OAuth web :
     ajouter l'URI de redirection `https://app.<domaine>/__/auth/handler`.
6. Refaire l'étape 2 avec la nouvelle adresse, puis tester la connexion
   Google dans Firefox et Safari.

## 5. Sauvegardes de la base (Neon)

Neon garde un **historique** de la base (« history window ») : on peut revenir
à n'importe quel moment de cette période (*instant restore*), par exemple
après une mauvaise migration. Durée selon l'offre (doc Neon, 29/11/2026) :

| Offre Neon | Par défaut | Maximum |
|---|---|---|
| Free | 6 heures | 6 heures (1 Go d'historique au plus) |
| Launch (payante) | 1 jour | 7 jours |
| Scale (payante) | 1 jour | 30 jours |

- Voir ou changer : console Neon → projet → *Settings* → *Postgres* →
  *History window*. Ne jamais la mettre à zéro (cela coupe la restauration).
- Restaurer : suivre la doc Neon « Instant restore » (lien plus bas), qui
  remet une branche à une date et une heure données.
- L'historique **ne protège pas** contre la suppression du projet Neon
  lui-même (Neon a une période de récupération séparée pour ça).
- Avec l'offre Free, une erreur vue plus de 6 h après est perdue. Avant les
  premiers vrais utilisateurs, il faut choisir (décision du propriétaire,
  car il y a un coût ou un compte en plus) : passer Neon en Launch (7 jours),
  ou un export quotidien `pg_dump` vers un stockage **privé**. Jamais dans
  ce dépôt ni dans les *artifacts* GitHub Actions : le dépôt est public et la
  base contient des données personnelles.

Doc Neon : https://neon.com/docs/postgres/backup-restore/backups

## 6. Effacement des messages expirés (#4)

La politique de confidentialité promet : « un message expiré est effacé de
notre base de données, avec sa position, 30 jours après son expiration ».

- **Qui le fait** : deux voies, la même fonction
  (`repository.PurgeExpiredMessages`) et les mêmes garde-fous.
  1. Le workflow GitHub `purge-expired-prod`
     (`.github/workflows/purge-expired-prod.yml`), **une fois par jour à 03:17
     UTC**, avec `go run ./cmd/purgeexpired`. **Il ne fait rien tant que le
     secret `PROD_DATABASE_URL` manque dans l'environnement GitHub
     `production`** (journal : « Secret absent : rien n'est fait ») ; c'est le
     même secret que `migrate-prod` (étapes dans le ticket #56, réservé au
     propriétaire).
  2. **Voie de secours : l'API de production elle-même** (`internal/service/retention.go`,
     #4). Une fois par heure, chaque instance regarde si le dernier passage a
     plus de 24 h (table `maintenance_runs`, migration 017, sous un verrou
     consultatif propre à la maintenance) ; une seule le réserve et efface,
     dans une goroutine, avec **sa propre connexion** (jamais une du pool des
     requêtes), au plus 3 minutes. Une requête n'attend jamais l'effacement et
     ne peut pas échouer à cause de lui. Un échec est retenté environ 1 h plus
     tard. Active par défaut seulement en production (`VERCEL_ENV=production`
     ou `APP_ENV=production` hors Vercel), jamais sur une preview ;
     `AUTO_PURGE=0` dans Vercel la coupe. Sur Vercel, une instance endormie
     ne compte pas les heures : le passage a lieu à la première vérification
     d'une instance réveillée après les 24 h. Si Vercel gèle l'instance
  pendant un passage, il peut finir en `timeout` (les lots déjà faits
  restent effacés, `last_count` peut être plus bas que la réalité) : il est
  repris environ 1 h plus tard.
  Les deux voies peuvent tourner le même jour : la seconde ne trouve
  simplement plus rien à effacer.
- **Ce qui est effacé** : les messages dont `expires_at` est passé depuis plus
  de 30 jours, avec leurs commentaires, j'aime, réactions, ouvertures de
  mystère et signalements (`ON DELETE CASCADE`). Une note sponsorisée
  expirée part aussi, **avec sa ligne `sponsored_campaigns`** (montant
  compris) : la trace d'une vente doit vivre dans la facture, pas dans cette
  table. Par lots de 500 (requêtes courtes), au plus 100 000 messages par
  passage ; le reste attend le lendemain.
- **Ce qui est gardé** : les notes sans expiration (`expires_at` vide :
  contenu de départ du compte officiel, mystères). Le compteur de zones
  explorées (`total_zones`) ne baisse pas quand de vieux messages partent.
- **Vérifier** :
  - workflow : GitHub → *Actions* → *Purge expired messages (production)* :
    le journal donne seulement un nombre (« N message(s) … efface(s) ») ou un
    code SQLSTATE, jamais la base ni un message ;
  - API : journaux Vercel, lignes `[retention]` (nombre de messages effacés,
    ou un code court) ; ou, dans la console Neon (propriétaire),
    `SELECT * FROM maintenance_runs;` : date du dernier passage
    (`started_at`, `finished_at`), nombre effacé (`last_count`) et code du
    dernier échec (`last_error`, SQLSTATE ou `timeout`). Aucune donnée
    personnelle dans cette table.
- **Lancer à la main** : même page → *Run workflow* (depuis `main`). Cocher
  « Compter seulement » pour voir combien de messages seraient effacés sans
  rien effacer.
- **En local** : `cd backend && PURGE_DATABASE_URL=postgres://… go run
  ./cmd/purgeexpired -dry-run` (sans `-dry-run` pour effacer). L'outil
  refuse moins de 30 jours (`-days`).
- Même groupe de concurrence que les migrations : voir la remarque « une
  seule exécution à la fois » de `docs/migrations.md` (une exécution marquée
  « cancelled » se relance).
- GitHub met en pause un workflow planifié après 60 jours sans activité sur
  le dépôt : si c'est le cas, le réactiver dans *Actions*.
- Les données effacées restent dans l'historique Neon (section 5) au plus
  30 jours, comme le disent les textes.

## 7. Avant la première vente

- Passer Vercel en **Pro** : l'offre Hobby est réservée à un usage non commercial.
- Publier les CGU et la politique de confidentialité définitives (#4).

## 8. E-mail de lancement à la liste d'attente (#109)

Promesse du site (partie « Liste d'attente » de la confidentialité) : **un
seul e-mail**, avec un **lien pour se désinscrire en un clic**, puis la liste
est **effacée**. À faire sur ton ordinateur, jamais dans un workflow
(adresses e-mail = données personnelles, et le journal d'un dépôt public est
public).

1. Préparer les liens (une ligne par personne : e-mail, langue, lien) :

   ```bash
   cd backend
   WAITLIST_DATABASE_URL='<valeur de DATABASE_URL_UNPOOLED>' \
     go run ./cmd/waitlist links -base https://geo-note-pi.vercel.app > ~/liens-geonote.csv
   ```

   `-base` = l'adresse de l'**API** de production (pas celle de l'appli
   web). Chaque e-mail contient **son** lien (colonne `unsubscribe_url`),
   dans la langue de la personne (colonne `locale`). Si l'outil d'envoi le
   permet, mets aussi ce lien dans les en-têtes `List-Unsubscribe: <lien>` et
   `List-Unsubscribe-Post: List-Unsubscribe=One-Click` (bouton
   « Se désinscrire » de Gmail ; un compte Gmail gratuit ne permet pas ces
   en-têtes et limite l'envoi à environ 500 personnes par jour).
   La commande affiche à la fin la **date limite** à donner à `purge`
   (`-before …`) : note-la. Une adresse qui commence par `= + - @` est
   laissée de côté (elle serait lue comme une formule dans un tableur) : la
   commande le signale, envoie-lui l'e-mail à la main.
2. Vérifier un lien : l'ouvrir affiche « Vous êtes désinscrit(e) » et la
   ligne disparaît (`go run ./cmd/waitlist count` baisse de 1). Fais-le avec
   une adresse de test inscrite toi-même, pas avec celle d'une vraie
   personne.
3. Envoyer l'e-mail : c'est un envoi vers l'extérieur, donc une action de
   Michel (sauf décision contraire du directeur).
4. **Juste après l'envoi** (après le dernier lot si l'envoi prend plusieurs
   jours), effacer la liste et le fichier CSV :

   ```bash
   WAITLIST_DATABASE_URL='<valeur de DATABASE_URL_UNPOOLED>' \
     go run ./cmd/waitlist purge -before '<date donnée par links>'
   rm ~/liens-geonote.csv
   ```

   La commande montre la base visée (nom d'hôte seulement) et le nombre de
   personnes, puis demande confirmation (`-yes` pour ne pas la poser). Elle
   n'efface que les personnes inscrites jusqu'à la date limite : une
   inscription arrivée après la préparation des liens (le formulaire
   `POST /api/v1/waitlist` reste ouvert) est gardée, puisqu'elle n'a pas reçu
   l'e-mail. Les liens déjà envoyés restent valides et affichent toujours la
   même page.

Un lien ouvert par un aperçu automatique de la messagerie efface aussi
l'adresse : sans conséquence, puisque la liste est effacée juste après
l'envoi.
