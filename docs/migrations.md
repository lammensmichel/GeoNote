# Migrations de la base de données

Les fichiers SQL sont dans `backend/migrations/` (`001_…up.sql`, `002_…`, …).
Le script `scripts/migrate.sh` les applique dans l'ordre, **une seule fois chacun**.
Il note ce qui est fait dans la table `schema_migrations`.

Il faut le client `psql` (paquet `postgresql-client`, ou `brew install libpq` sur Mac).

## Production : automatique après chaque fusion (GitHub Actions)

Le workflow **Migrate production** (`.github/workflows/migrate-prod.yml`)
applique les migrations manquantes sur Neon à chaque fusion dans `main` qui
touche `backend/migrations/`. Il ne tourne jamais sur une pull request.

- Il n'applique que des migrations **additives** (`scripts/check-additive.sh`) :
  si une migration à faire contient `DELETE`, `TRUNCATE`, `UPDATE`, `RENAME`,
  `RULE`, `EXECUTE` (SQL dynamique), un `DROP` qui peut perdre des données
  (table, colonne…), un `CASCADE` hors clé étrangère, un `TYPE` dans un
  `ALTER TABLE`, un `COMMIT`/`BEGIN` hors corps de fonction,
  une fonction PostGIS comme `DropGeometryColumn`, `SET SCHEMA`,
  `SET UNLOGGED`, un antislash (méta-commande psql), des guillemets `$tag$`
  ou deux chaînes `'…'` séparées par un retour à la ligne (PostgreSQL les
  colle : `'DEL'` + `'ETE'` = `'DELETE'`),
  **rien n'est appliqué**, le workflow passe en rouge (code 10) et la
  migration reste à Michel (à la main, plus bas). Le texte des chaînes `'…'`
  est vérifié lui aussi. Par prudence, ces mots sont refusés même dans le corps
  d'une fonction ou dans un commentaire `COMMENT ON` : une fausse alerte coûte
  seulement une application à la main. Écrire les corps de fonction entre `$$`.
- Le journal (public) n'affiche ni l'URL, ni le serveur, ni l'utilisateur, ni
  le mot de passe, ni aucune donnée : les lignes lues par une migration sont
  jetées et une erreur SQL est réduite au fichier, à la ligne et au code
  SQLSTATE (ex. `23505` = doublon, `55P03` = verrou attendu plus de 10 s : il
  suffit de relancer). Pour lire le message complet, relancer à la main.
- Sans le secret, il ne fait rien et reste vert (message « Secret
  PROD_DATABASE_URL absent »). La voie manuelle ci-dessous reste alors la seule.
- Le relancer à la main : onglet *Actions* → *Migrate production* →
  *Run workflow* (branche `main` seulement).
- Le code part sur Vercel en même temps : une migration doit donc toujours
  laisser fonctionner le code déjà en ligne. Le contrôle protège les
  **données**, pas cette compatibilité : un `DROP FUNCTION` d'une fonction
  encore utilisée par l'API passe. C'est à la relecture de le voir.
- **Vercel déploie même si la migration est refusée ou échoue.** Si du nouveau
  code a besoin d'une migration, fusionner d'abord la migration seule, vérifier
  que *Migrate production* est vert, puis fusionner le code.
- Une seule exécution à la fois sur la base (migrations, import du contenu et
  effacement quotidien `purge-expired-prod`, 03:17 UTC). GitHub n'en garde
  qu'**une en attente** : lancer l'import (ou l'effacement planifié) pendant
  qu'une migration attend peut annuler cette migration. Ne pas lancer l'import tant
  que *Migrate production* n'est pas fini ; si une exécution est marquée
  « cancelled », la relancer (elle applique tout ce qui manque).

### Ajouter le secret (Michel, une seule fois, 2 minutes)

1. Dans Vercel → projet API → *Settings* → *Environment Variables*, copier la
   valeur de `DATABASE_URL_UNPOOLED` (connexion directe Neon, sans pooler).
2. Sur GitHub → dépôt → *Settings* → *Environments* : ouvrir `production`
   **s'il existe déjà**, sinon *New environment*, nom `production`. (La première
   exécution du workflow crée cet environnement toute seule, mais **sans
   aucune protection**.)
3. **D'abord la protection, avant le secret** : *Deployment branches and tags* →
   *Selected branches and tags* → ajouter `main`. Vérifier que `main` est la
   seule ligne. Sans cela, un workflow de n'importe quelle branche pourrait
   lire le secret. Ne pas cocher *Required reviewers* (sinon chaque fusion
   attend un clic).
4. **Ensuite seulement le secret** : *Environment secrets* → *Add environment
   secret* : nom `PROD_DATABASE_URL`, valeur = l'URL copiée. **Pas** en
   « repository secret » : il serait lisible depuis n'importe quelle branche.
5. Onglet *Actions* → *Migrate production* → *Run workflow* sur `main` :
   la première exécution applique ce qui attend (la fin du journal montre
   l'état, comme `make migrate-status`). Une fois le secret en place, toute
   fusion qui touche une migration (ou ce workflow) l'applique aussitôt.

Si la base n'a encore aucune migration enregistrée, le script s'arrête et
demande un `--baseline` : à faire une fois à la main (voir plus bas).

### Secours : l'API applique ce qui manque au démarrage

Tant que le secret ci-dessus manque (ou si le workflow ne tourne pas),
l'API de production applique elle-même, à chaque démarrage d'une instance
Vercel, les migrations **additives** qui manquent (`backend/internal/dbmigrate`,
ticket #72). Les fichiers SQL sont inclus dans le binaire
(`backend/migrations/embed.go`).

- Mêmes règles que le workflow : même table `schema_migrations`, même
  contrôle « additive » (copie en Go de `scripts/check-additive.sh`, testée
  sur les mêmes cas et comparée au script en CI). **Une seule migration
  refusée et rien n'est appliqué** ; elle reste à Michel, à la main.
- Jamais les données de test (`002_seed_data`).
- Base avec des tables mais aucune migration enregistrée : rien n'est fait
  (il faut d'abord le `--baseline` à la main, plus bas). Une base **vide**
  n'est pas créée non plus : 001 et 003 ne sont pas additives (`UPDATE` dans
  un déclencheur), on la crée à la main.
- Chaque migration a sa transaction, avec un verrou Postgres
  (`pg_try_advisory_xact_lock`) : si plusieurs instances démarrent en même
  temps, une seule applique ; les autres n'attendent pas et démarrent
  aussitôt. `scripts/migrate.sh` prend le même verrou : le workflow et l'API
  ne travaillent jamais en même temps. Sous ce verrou, le script relit
  `schema_migrations` : si l'API a été plus rapide, il affiche
  `deja faite NNN_…` et passe à la suivante, sans erreur. `--baseline`
  marque toutes ses versions en une seule transaction, sous le même verrou
  (tout ou rien). Le
  verrou suit la transaction, donc il marche aussi avec l'URL du pooler
  Neon. La connexion utilisée est ensuite fermée (une migration qui change
  sa session ne touche pas les autres requêtes). En cas d'erreur, rien n'est
  gardé de cette migration ; nouvel essai au démarrage suivant.
- L'API démarre **toujours**, même après un refus ou une erreur. Le journal
  Vercel montre une ligne `[migrations] …` : version appliquée, ou version
  refusée et pourquoi, ou étape en erreur avec seulement le code SQLSTATE.
  Jamais l'URL de la base ni le texte d'une erreur SQL.
- **Vérifier sans les journaux** (ticket #80) : ouvrir
  `https://geo-note-pi.vercel.app/api/v1/health`. Le champ `schema` vaut
  `a_jour` (toutes les migrations incluses dans l'API sont enregistrées dans
  `schema_migrations`, sans compter `002_seed_data`), `en_attente` (au moins
  une manque, ou la table `schema_migrations` n'existe pas : dans ce cas,
  `--baseline` à la main, réservé à Michel) ou `inconnu` (lecture
  impossible ; la santé reste `ok`). Une lecture de `schema_migrations`
  à la fois par instance (un résultat `a_jour` est gardé 30 s, `en_attente`
  et `inconnu` 5 s : une rafale sur `/health` ne prend pas tout le pool),
  aucun nom de table ou de migration, aucune erreur dans la réponse.
- Base à jour : une seule lecture de `schema_migrations`, aucun verrou.
- Actif seulement en production : `VERCEL_ENV=production` sur Vercel
  (**jamais sur une preview** de branche, qui peut partager la base de
  production mais porte du code pas encore relu), ou `APP_ENV=production`
  hors Vercel. Pour le couper : `AUTO_MIGRATE=0` dans Vercel. En local il est
  coupé (Docker crée la base) ; `AUTO_MIGRATE=1` l'active.
- **Attention :** `AUTO_MIGRATE=1` force l'activation partout où la variable
  est posée. Dans Vercel, une variable posée sur *All Environments* vaut
  aussi pour les previews de branche : une preview appliquerait alors ses
  migrations pas encore relues sur la base de production. Ne pas poser
  `AUTO_MIGRATE=1` sur Vercel (inutile : la production l'a par défaut) ; si
  besoin, `AUTO_MIGRATE=0` seulement, sur *Production*.
- Le rôle de `DATABASE_URL` doit pouvoir créer des tables (c'est le cas du
  rôle propriétaire Neon utilisé aujourd'hui).
- Ce secours ne remplace pas la règle ci-dessous : une migration doit
  toujours laisser fonctionner le code déjà en ligne.

### Contenu de départ en production

Le workflow manuel **Seed starter content (production)**
(`.github/workflows/seed-content-prod.yml`, même environnement et même
secret ; jamais en même temps que les migrations) lance
`cmd/seedcontent` sur `docs/marketing/contenu-depart/*.csv` :
*Actions* → *Seed starter content (production)* → *Run workflow*.
Sans cocher *apply*, il vérifie seulement les fichiers ; avec *apply*, il
importe (le relancer n'ajoute pas de doublon). Avant, le compte officiel doit
avoir le rôle `official` (docs/contenu-depart.md).

### Contenu de départ par migration (016 et 020, tickets #79 et #10)

Voie de secours quand le secret manque : `016_contenu_depart.up.sql` contient
les messages des 4 premiers CSV de ville (Bruxelles, Liège, Louvain-la-Neuve,
Namur), et `020_contenu_gent_leuven.up.sql` ceux de Gand et Leuven (87 notes,
ajoutées après 016, qui ne change plus), en `INSERT` seulement. Elles passent donc par
le même chemin que les autres migrations additives (workflow *Migrate
production*, ou l'API au démarrage). Ce que fait chacune :

- Elle crée le compte officiel `GeoNote` **seulement si aucun compte n'a le
  rôle `official`** : sans mot de passe (connexion refusée), adresse
  `officiel@geonote.invalid` (domaine réservé, aucun courrier possible).
  Si le nom ou l'adresse est déjà pris par un autre compte, rien n'est créé
  et aucun message n'est inséré : il faut alors suivre docs/contenu-depart.md.
- Les messages vont au plus ancien compte `official`. Mêmes valeurs que
  l'import : publics, sans expiration, mystères à 50 m avec leur accroche.
- Même règle de doublon que `seedcontent` (même auteur, même texte, même
  point à 1 m près) : la relancer, ou lancer ensuite le workflow *Seed
  starter content*, n'ajoute rien. Une capsule dont la date est passée au
  moment de la migration est sautée.
- Comme l'import, elle ne touche pas les compteurs de zone : les appareils
  ouverts voient les messages au prochain rechargement.

**Attention : 016 est notée « appliquée » même si elle n'a rien inséré**
(nom `GeoNote` ou adresse déjà pris). `schema` = `a_jour` dans
`GET /health` ne suffit donc pas. Contrôle, dans la console SQL de Neon :

```sql
SELECT count(*) FROM messages m JOIN users u ON u.id = m.user_id WHERE u.role = 'official';
```

0 = rien n'a été importé : suivre docs/contenu-depart.md (étapes 2 à 5).
Sinon, comparer ce nombre aux messages des 6 CSV (moins les
capsules dont la date était passée). La même remarque vaut pour 020.

**Régénérer une migration de contenu si ses CSV changent avant sa fusion**
(jamais après ; 016 est déjà fusionnée). Exemple pour 020, avec ses seuls CSV :

```bash
cd backend
go run ./cmd/seedcontent -author GeoNote -emit-sql migrations/020_contenu_gent_leuven.up.sql \
  ../docs/marketing/contenu-depart/gent.csv ../docs/marketing/contenu-depart/leuven.csv
```

Les mêmes contrôles que l'import s'appliquent (une ligne fausse = rien
n'est écrit) ; les fichiers de `a-relever/` sont refusés. Le fichier écrit
doit passer `scripts/check-additive.sh` (l'outil le vérifie déjà) : un texte
qui contient `\`, `$` ou un mot SQL refusé (`DELETE`, `UPDATE`, `DROP`…)
ne peut pas passer par une migration et s'importe avec *Seed starter
content*.

**Une nouvelle ville** va dans une nouvelle migration au numéro suivant,
générée avec seulement ses CSV (exemple : 020 avec `gent.csv` et
`leuven.csv`). Le test `TestMigration016Integration` lit la liste
`contentMigrations` : y ajouter le nouveau fichier.

**Après la fusion**, 016 (comme 020) ne change plus (une migration appliquée n'est
jamais relue) : toute correction du contenu passe par `seedcontent`
(docs/contenu-depart.md), jamais par une 016 modifiée.

## Production à la main (Neon)

1. Dans Vercel → projet API → *Settings* → *Environment Variables*, copier la valeur
   de `DATABASE_URL_UNPOOLED` (connexion directe, sans pooler : à préférer pour les migrations).
2. Dans un terminal, à la racine du dépôt :

   ```bash
   DATABASE_URL='postgres://…' make migrate-status   # ce qui reste à faire, sans rien changer
   DATABASE_URL='postgres://…' make migrate          # applique ce qui manque
   ```

   Mettez l'URL devant la commande (ne l'exportez pas dans le terminal : un
   `make migrate` « local » viserait sinon la production). Ne la committez jamais.
3. Le script affiche la base visée (sans mot de passe) et demande de taper `oui`
   pour une base distante.
4. Il finit par « PostGIS est actif ». Sinon, il s'arrête avec une erreur.

À relancer après chaque fusion qui ajoute un fichier dans `backend/migrations/`,
tant que le secret `PROD_DATABASE_URL` n'est pas en place, ou pour une migration
refusée par le workflow (non additive).

## En local (Docker)

Docker crée la base au premier démarrage en lisant tous les fichiers SQL
présents à ce moment-là, mais sans remplir `schema_migrations`. La première fois
seulement, indiquez la dernière migration que votre base contient déjà :

```bash
make migrate-baseline UPTO=007   # marque 001 à 007 comme faites, pas les suivantes
```

Si la base a été créée avant une migration (par exemple sans la table
`reactions` de 006), mettez le numéro d'avant (`UPTO=005`) : le script
appliquera ensuite les suivantes. En cas de doute, une base locale peut être
recréée avec `make dev-reset` (efface les données).

Ensuite, `make migrate` applique les nouvelles migrations comme en production.

## Règles

- Une migration ne se modifie jamais une fois fusionnée : on en ajoute une nouvelle,
  numérotée à la suite (`008_mon_sujet.up.sql`).
- Chaque fichier est appliqué dans une transaction : en cas d'erreur, rien n'est gardé
  et le script s'arrête. Donc pas de `BEGIN;`/`COMMIT;` ni de `CONCURRENTLY`
  dans un fichier (le script les refuse).
- Les données de test (`002_seed_data`) ne sont **jamais** appliquées sans `--seed`,
  et `--seed` n'est accepté que sur `localhost` (comptes au mot de passe connu).
- Lancer le script une seule fois à la fois.
