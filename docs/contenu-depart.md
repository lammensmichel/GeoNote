# Contenu de départ — compte officiel et import

Ticket #10. Le contenu de départ (fichiers CSV de `docs/marketing/contenu-depart/`, ticket #18) est publié par **un seul compte officiel GeoNote**. Aucun faux utilisateur : tout est signé GeoNote.

## Ce que fait le rôle `official`

- `users.role` vaut `user` (tout le monde) ou `official`. Il se donne **uniquement en SQL**, jamais par l'API ni par l'appli.
- Les messages du compte officiel **ne comptent pas** dans le classement (`get_leaderboard`) ni dans la détection d'événements (`detect_events`) : l'import pose beaucoup de messages au même endroit d'un coup, ce ne doit pas créer un faux « événement en direct ».
- Ils comptent dans la carte de chaleur : c'est du vrai contenu, visible sur la carte.
- Le badge « GeoNote » dans l'appli viendra dans une PR suivante (même ticket).

## Étapes (une seule fois, par Michel)

**Si la migration `016_contenu_depart` a déjà créé le compte** (ticket #79 ; contrôle dans docs/migrations.md, « Contenu de départ par migration ») : sautez les étapes 2 et 3. Le compte `GeoNote` existe déjà avec le rôle `official`, et le nom `GeoNote` est donc pris. Les étapes 4 et 5 (ou le workflow *Seed starter content*) n'ajoutent alors que ce qui manque.

1. Appliquer les migrations : `make migrate` (applique `014_official_account`).
2. Créer le compte dans l'appli, avec le nom d'utilisateur `GeoNote` et une adresse e-mail de GeoNote (pas une adresse personnelle).
3. Lui donner le rôle officiel, dans la console SQL de Neon. On cible **l'adresse e-mail**, pas le nom (n'importe qui peut réserver un nom d'utilisateur) :

   ```sql
   UPDATE users SET role = 'official' WHERE email = '<adresse e-mail du compte GeoNote>';
   SELECT username, email, role FROM users WHERE role = 'official';
   ```

   Le `SELECT` doit montrer une seule ligne : le compte GeoNote. Si le nom `GeoNote` était déjà pris par quelqu'un d'autre à l'étape 2, choisissez un autre nom et utilisez-le dans `-author`.

4. Vérifier les fichiers, sans rien écrire :

   ```bash
   cd backend
   go run ./cmd/seedcontent -author GeoNote ../docs/marketing/contenu-depart/*.csv
   ```

   Chaque ligne fausse est listée avec son numéro. Un fichier qui contient une erreur n'est pas importé du tout.

5. Importer :

   ```bash
   SEED_DATABASE_URL='postgres://…' go run ./cmd/seedcontent -author GeoNote -apply ../docs/marketing/contenu-depart/*.csv
   ```

   `SEED_DATABASE_URL` (obligatoire, `DATABASE_URL` n'est jamais utilisé) : l'URL directe de Neon, comme pour les migrations. Ne la collez jamais dans un fichier du dépôt. L'outil affiche l'hôte, la base et l'auteur, puis demande confirmation : tapez `o` (ou `oui`) pour écrire, toute autre réponse annule. Sans réponse possible (script, CI), il refuse d'écrire, sauf avec `-yes`.

   Sans PC : une fois le secret `PROD_DATABASE_URL` ajouté sur GitHub, le workflow manuel *Seed starter content (production)* fait les étapes 4 et 5 (case *apply* pour écrire). Voir docs/migrations.md.

   Sans le secret : la migration `016_contenu_depart` (ticket #79) crée le compte et importe les mêmes messages, par le chemin des migrations. Voir docs/migrations.md, « Contenu de départ par migration ».

## Bon à savoir

- **Relancer ne crée pas de doublon** : un message du même auteur, avec le même texte, au même point (≈ 1 m) est sauté. Pour corriger une ligne déjà importée, il faut supprimer l'ancien message (dans l'appli, avec le compte officiel) avant de relancer.
- **Compte créé par la migration 016** : personne ne peut s'y connecter (pas de mot de passe, adresse en `.invalid`). Corriger ou supprimer une de ses notes se fait donc **en SQL à la main, dans la console Neon : réservé à Michel**. Ensuite, relancer l'import ajoute la version corrigée.
- Chaque fichier est importé en une transaction : tout ou rien.
- Les messages importés sont publics et **n'expirent pas** (décision du 27/11 dans #18). Les capsules apparaissent à leur date (`scheduled_at`) ; une capsule dont la date est déjà passée est ignorée avec un avertissement.
- Les mystères ont un rayon de 50 m. Leur `accroche` est enregistrée (`messages.teaser`) ; son affichage dans l'API et l'appli viendra dans une PR suivante.
- La colonne `langue` est vérifiée (`fr`, `nl`, `en`) mais pas enregistrée.
- Les appareils déjà ouverts sur la carte verront les nouveaux messages au prochain rechargement (l'import ne passe pas par l'API, donc pas par les compteurs de zone).
- Positions vérifiées : en Belgique (garde-fou contre lat/lng inversées). Un contrôle sur openstreetmap.org reste conseillé (voir le README des fichiers).
