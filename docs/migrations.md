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
  si une migration à faire contient `DELETE`, `TRUNCATE`, `UPDATE`, un `DROP`
  qui peut perdre des données (table, colonne…), un `CASCADE` hors clé
  étrangère ou un changement de type de colonne, **rien n'est appliqué**, le
  workflow passe en rouge et la migration reste à Michel (à la main, plus bas).
  Par prudence, un `UPDATE` dans le corps d'une fonction est aussi refusé.
- Le journal (public) n'affiche ni l'URL ni le nom du serveur.
- Sans le secret, il ne fait rien et reste vert (message « Secret
  PROD_DATABASE_URL absent »). La voie manuelle ci-dessous reste alors la seule.
- Le relancer à la main : onglet *Actions* → *Migrate production* →
  *Run workflow* (branche `main` seulement).
- Le code part sur Vercel en même temps : une migration doit donc toujours
  laisser fonctionner le code déjà en ligne (c'est la règle « additive »).

### Ajouter le secret (Michel, une seule fois, 2 minutes)

1. Dans Vercel → projet API → *Settings* → *Environment Variables*, copier la
   valeur de `DATABASE_URL_UNPOOLED` (connexion directe Neon, sans pooler).
2. Sur GitHub → dépôt → *Settings* → *Secrets and variables* → *Actions* →
   *New repository secret* : nom `PROD_DATABASE_URL`, valeur = l'URL copiée.
3. Onglet *Actions* → *Migrate production* → *Run workflow* sur `main` :
   la première exécution applique ce qui attend (la fin du journal montre
   l'état, comme `make migrate-status`).

Si la base n'a encore aucune migration enregistrée, le script s'arrête et
demande un `--baseline` : à faire une fois à la main (voir plus bas).

### Contenu de départ en production

Le workflow manuel **Seed starter content (production)**
(`.github/workflows/seed-content-prod.yml`, même secret) lance
`cmd/seedcontent` sur `docs/marketing/contenu-depart/*.csv` :
*Actions* → *Seed starter content (production)* → *Run workflow*.
Sans cocher *apply*, il vérifie seulement les fichiers ; avec *apply*, il
importe (le relancer n'ajoute pas de doublon). Avant, le compte officiel doit
avoir le rôle `official` (docs/contenu-depart.md).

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
