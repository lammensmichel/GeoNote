# Contenu de départ — fichiers d'import (ticket #18)

Messages publiés par le compte officiel **GeoNote** au lancement, pour que la carte ne soit pas vide. Ils seront importés avec l'outil `backend/cmd/seedcontent` (ticket #10). Aucun faux utilisateur : tout est signé GeoNote.

## Fichiers

| Fichier | Messages | Standard | Mystère | Capsule | Langues |
| --- | --- | --- | --- | --- | --- |
| `bruxelles.csv` (Ixelles, Saint-Gilles, ULB/VUB) | 34 | 22 | 7 | 5 | FR 26, NL 8 |
| `louvain-la-neuve.csv` | 30 | 24 | 2 | 4 | FR 25, NL 3, EN 2 |
| `liege.csv` | 29 | 18 | 6 | 5 | FR 24, NL 3, EN 2 |
| `namur.csv` | 33 | 23 | 8 | 2 | FR 27, NL 4, EN 2 |
| **Total** | **126** | **87** | **23** | **16** | |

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
- Les 41 mystères d'origine (23 dans les fichiers de ville et 18 dans `a-relever/` depuis le 09/12) suivent le même format : « Énigme : … Réponse : … » ou « Raadsel: … Antwoord: … ».
- Deux marques retirées (Liège).

## Contrôle des positions des mystères (09/12)

Un mystère ne se lit qu'à environ 50 m du point. Les 41 positions ont été recontrôlées avec des sources publiques (OpenStreetMap inaccessible), comme demandé par le directeur le 08/12 dans #18.

- **23 mystères gardés** : point à moins d'environ 30 m de l'objet selon une source publique (Wikipédia, inventaires du patrimoine, Structurae, Street Art Cities, Waymarking…), ou objet sur la façade d'un bâtiment dont la position est sourcée.
- **18 mystères mis de côté** dans `a-relever/mysteres.csv` (non importé : l'outil ne lit que les `*.csv` de ce dossier). Aucune source ne donne une position assez précise de l'objet. Ils reviennent dans les fichiers après un relevé sur place au téléphone. Pour remettre une ligne dans un fichier de ville, enlever la première colonne `zone` : elle n'existe que dans `a-relever/mysteres.csv`, et l'outil refuse un en-tête différent.
  - Bruxelles : pavillon Malibran, tympan de Saint-Boniface, buste de Depage, monument Ferrer (ULB), bâtiment Braem et « Denker in alle staten » (VUB). **La Porteuse d'eau** (Barrière de Saint-Gilles) a été démontée le 03/03/2026 pour travaux, retour annoncé à l'automne 2027 ([Brussels Times](https://www.brusselstimes.com/2000712/why-is-the-iconic-water-carrier-statue-in-saint-gilles-being-removed)).
  - Namur : cheminée de la citadelle, monument Théodore Baron, plaque d'Henri Michaux, faculté d'informatique de l'UNamur, arches du pont de Jambes (le point était au milieu du tablier, d'où on ne voit pas les arches).
  - Liège : cour du palais des Princes-Évêques (le point était celui du palais entier, à environ 70 m de l'entrée).
  - Louvain-la-Neuve : pavé de Leuven, « Hommage au corps en douze fragments », fontaine aux masques (à réécrire aussi : l'eau coule par temps de pluie, d'après [cette étude UCLouvain](https://research.dial.uclouvain.be/bitstreams/0dcffc01-fab9-4d86-8a7c-3fdd305a5b76/download)), ronde des menhirs, fontaine « crotte de mammouth ».
- **Corrigés** :
  - Rue Vanderschrick (Saint-Gilles) : le point était à environ 270 m de la rue. Nouveau point devant le n° 19, entre les n° 17 et 21 ([pss-archi n° 17](https://www.pss-archi.eu/immeubles/BE-21013-18096.html), [n° 21](https://www.pss-archi.eu/immeubles/BE-21013-18098.html)). Le nombre de façades et la date « vers 1900 » sont retirés : les sources ne concordent pas.
  - Place Flagey : l'énigme dit maintenant que l'église porte l'ancien nom de la place (Sainte-Croix), sans dire que la place tenait son nom d'elle ; « avant 1860 » devient « au milieu du XIXe siècle » ([Wikipédia](https://en.wikipedia.org/wiki/Place_Eug%C3%A8ne_Flagey)).
  - Résidence de la Cambre : classée en 2005, pas en 2006 ([Wikipédia](https://en.wikipedia.org/wiki/R%C3%A9sidence_de_la_Cambre)).
  - Fontaine Saint-Jean-Baptiste (Liège) : « en face du n° 46 » de la rue Hors-Château ([AWaP](https://lampspw.wallonie.be/dgo4/site_ipic/index.php/pdf/fiche/62024-INV-2024-01)).
  - Cathédrale Saint-Aubain (Namur) : « la tour est médiévale » au lieu de « XIIIe siècle » ; l'inventaire wallon date sa base du XIe siècle et son sommet de 1648 ([AWaP](https://lampspw.wallonie.be/dgo4/site_ipic/index.php/pdf/fiche/92094-INV-0644-01)).
- **À regarder sur place avant l'import**, si possible : les mini-sculptures d'Isaac Cordal à l'Hôtel de Ville de Namur (plusieurs autres figurines de l'artiste ont disparu en ville, d'après [Street Art Cities](https://streetartcities.com/markers/33117)).
