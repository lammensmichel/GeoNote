# Contenu de départ — fichiers d'import (ticket #18)

Messages publiés par le compte officiel **GeoNote** au lancement, pour que la carte ne soit pas vide. Ils seront importés avec l'outil `backend/cmd/seedcontent` (ticket #10). Aucun faux utilisateur : tout est signé GeoNote.

## Fichiers

| Fichier | Messages | Standard | Mystère | Capsule | Langues |
| --- | --- | --- | --- | --- | --- |
| `bruxelles.csv` (Ixelles, Saint-Gilles, ULB/VUB) | 41 | 22 | 14 | 5 | FR 31, NL 10 |
| `louvain-la-neuve.csv` | 35 | 24 | 7 | 4 | FR 29, NL 4, EN 2 |
| `liege.csv` | 30 | 18 | 7 | 5 | FR 25, NL 3, EN 2 |
| `namur.csv` | 38 | 23 | 13 | 2 | FR 32, NL 4, EN 2 |
| **Total** | **144** | **87** | **41** | **16** | |

Gand et Leuven (92 messages, surtout en néerlandais) arriveront dans une PR suivante, après relecture par un néerlandophone.

## Format

```
texte,lat,lng,type,langue,accroche,scheduled_at,hashtags
```

- `texte` : le message (500 octets max). Pour un mystère, c'est le texte révélé après le déverrouillage (énigme + réponse).
- `lat`, `lng` : WGS 84 (EPSG:4326), 5 décimales.
- `type` : `standard`, `mystery` ou `capsule`.
- `langue` : `fr`, `nl` ou `en`.
- `accroche` : mystères seulement, 120 caractères max, visible avant le déverrouillage (champ `teaser`).
- `scheduled_at` : capsules seulement, ISO 8601 à minuit heure de Bruxelles.
- `hashtags` : séparés par des virgules, sans `#`.

Les messages officiels importés n'expirent pas (`expires_at` vide), décision du 27/11 dans #18.

## Règles

- Uniquement des lieux publics (monuments, places, art public, bâtiments universitaires, parcs). Aucun commerce, aucune marque, aucun avis.
- Les personnes citées sont des figures historiques ou publiques, sur des faits publics.
- Chaque fait et chaque position ont une source vérifiée, notée ligne par ligne dans le document de travail (privé).

## Lignes retirées en attendant une vérification sur place

Elles ne sont pas dans les fichiers et seront ajoutées une fois vérifiées.

- Louvain-la-Neuve : n° 5, 27, 28, 29, 31, 36, 37 (position approximative), n° 41 (date 2027 pas encore publiée).
- Liège : n° 25 et 31 (objet peut-être à plus de 50 m du point), n° 16, 26, 27, 30, 32 (fresques à revoir).
- Namur : n° 20, 21, 29 (dates des Fêtes de Wallonie 2027 à confirmer).

## Corrections du 04/12 (relecture du directeur)

- Namur : les 13 mystères suivent maintenant le format « Énigme : … Réponse : … », comme Bruxelles et Louvain-la-Neuve.
- Messages au même point : décalés d'environ 4 m pour ne pas se superposer sur la carte (Bruxelles 5, Louvain-la-Neuve 8, Namur 1).
- Faits datés retirés ou réécrits, car ces messages n'expirent pas : jours de pêche aux étangs d'Ixelles, horaires des Terrasses des Minimes (Liège), date de réouverture du Stade des Jeux (Namur : « sa restauration a commencé en 2024 », d'après L'Avenir et la DH, 21/08/2024).

## Corrections du 07/12 (relecture du directeur après #51)

- Faits corrigés, avec source :
  - Rops (Namur) : « Les Épaves » date de 1866 ([page de titre](https://gutenberg.org/files/26710/26710-h/26710-h.htm)).
  - Grétry (Liège) : le procès portait sur son cœur, revenu à Liège en 1828 ; statue de 1842, déplacée devant l'Opéra en 1866 ([ULiège, P. Raxhon](https://orbi.uliege.be/handle/2268/331332)).
  - Musée d'Ixelles : « presque toutes » les affiches de Toulouse-Lautrec (toutes sauf une selon la [DH, 2004](https://www.dhnet.be/archives-journal/2004/11/08/la-belle-epoque-saffiche-IZ756KIU3RBPPKX4XY4Y7FIXTM/)).
  - Montagne de Bueren (Liège) : les Franchimontois ne sont pas passés par cet escalier, construit au XIXe siècle ([Visitez Liège](https://visitezliege.be/en/offre/montagne-de-bueren), [Histoires de Liège](https://histoiresdeliege.wordpress.com/2023/10/16/la-montagne-de-bueren/)).
- Les 41 mystères des 4 fichiers suivent le même format : « Énigme : … Réponse : … » ou « Raadsel: … Antwoord: … ».
- Deux marques retirées (Liège).

Avant l'import, un contrôle rapide des positions sur openstreetmap.org reste conseillé.
