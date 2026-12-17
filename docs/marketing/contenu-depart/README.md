# Contenu de départ — fichiers d'import (ticket #18)

Messages publiés par le compte officiel **GeoNote** au lancement, pour que la carte ne soit pas vide. Ils seront importés avec l'outil `backend/cmd/seedcontent` (ticket #10). Aucun faux utilisateur : tout est signé GeoNote.

## Fichiers

| Fichier | Messages | Standard | Mystère | Capsule | Langues |
| --- | --- | --- | --- | --- | --- |
| `bruxelles.csv` (Ixelles, Saint-Gilles, ULB/VUB) | 40 | 22 | 13 | 5 | FR 29, NL 11 |
| `louvain-la-neuve.csv` | 35 | 24 | 7 | 4 | FR 30, NL 3, EN 2 |
| `liege.csv` | 29 | 18 | 6 | 5 | FR 24, NL 3, EN 2 |
| `namur.csv` | 33 | 23 | 8 | 2 | FR 27, NL 4, EN 2 |
| **Total** | **137** | **87** | **34** | **16** | |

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

## Mystères de remplacement (11/12)

Décision du directeur du 11/12 dans #18 : remplacer les mystères mis de côté par d'autres, sur des objets dont la position vient d'une source publique. 11 mystères ajoutés : Louvain-la-Neuve passe de 2 à 7, Bruxelles de 7 à 13. OpenStreetMap et Wikidata restent inaccessibles depuis la session de l'agent ; les coordonnées viennent des pages citées ci-dessous.

Quand un mystère tombe sur le point d'une note standard, il est décalé d'environ 4 m vers le nord (Musée L : 4 m vers le sud, à cause de la capsule voisine).

### Louvain-la-Neuve

| Objet | Coordonnées (source) | Faits (sources) |
| --- | --- | --- |
| Monument Georges Lemaître, place des Sciences (craie) | [komoot 5896154](https://www.komoot.com/fr-fr/highlight/5896154), point posé par un utilisateur ; à ~43 m du Musée L, cohérent | [National Geographic](https://www.nationalgeographicla.com/viajes/2021/11/la-ciudad-belga-donde-surgio-la-teoria-del-big-bang) (craie, tableau de cuivre), komoot (socle, Gigi Warny) |
| Musée L, piliers en L | [Wikipédia](https://en.wikipedia.org/wiki/Mus%C3%A9e_L) et [komoot 5583246](https://www.komoot.com/highlight/5583246), à 17 m l'un de l'autre | [Wikipédia](https://en.wikipedia.org/wiki/Mus%C3%A9e_L) |
| Fontaine Léon et Valérie, place de l'Université (livre) | [komoot 5892806](https://www.komoot.com/highlight/5892806) | [L'Avenir](https://www.lavenir.net/cnt/dmf20180420_01158703/photos-ces-oeuvres-d-art-a-ne-pas-manquer-au-coin-de-votre-rue), komoot |
| La main au diplôme, façade des Halles (à 10 m de la fontaine) | [komoot 5893963](https://www.komoot.com/highlight/5893963) | [Tourisme OLLN](https://en.tourisme-olln.be/explore/awaken-your-senses/touch), [UCLouvain](https://www.uclouvain.be/fr/patrimoine/les-halles-universitaires) |
| Clocher de l'église Saint-François d'Assise (4 échancrures) | [komoot 6286399](https://www.komoot.com/fr-fr/highlight/6286399) et [Religiana](https://religiana.com/node/9821), à 24 m l'un de l'autre | [UCLouvain](https://www.uclouvain.be/fr/patrimoine/eglise-saint-francois), [AWaP](https://lampspw.wallonie.be/dgo4/site_ipic/index.php/pdf/fiche/25121-INV-0074-01) (Jean Cosse) |

Écartés : Aula Magna (la note standard au même point parle déjà d'un « navire de verre », la réponse serait donnée), Porteur d'eau de Thérèse Chotteau (une seule source, arrondie à la seconde), ferme du Biéreau (deux sources à 70 m l'une de l'autre).

### Bruxelles

| Objet | Coordonnées (source) | Faits (sources) |
| --- | --- | --- |
| Hôtel Hannon, « La Fileuse » de Victor Rousseau | [Wikipédia](https://en.wikipedia.org/wiki/H%C3%B4tel_Hannon), précision ~15 m ; une seule source | [Wikipédia](https://en.wikipedia.org/wiki/H%C3%B4tel_Hannon), [Belvicci](https://www.belvicci.com/sight/belgium/bruxelles-sud-brussel-zuid-brugmann-quarter/hotel-hannon-huis-hannon), [Inside Art Nouveau](https://insideartnouveau.eu/en_building_Q941560) |
| Hôtel de ville de Saint-Gilles, soubassement en granit rose | [Wikipédia](https://en.wikipedia.org/wiki/Saint-Gilles_Municipal_Hall) et [Waymarking wm14B59](https://www.waymarking.com/waymarks/wm14B59_Htel_de_ville_de_Saint_Gilles_Saint_Gilles_Bruxelles_Belgium), à 1 m l'un de l'autre | Waymarking [wm14B59](https://www.waymarking.com/waymarks/wm14B59_Htel_de_ville_de_Saint_Gilles_Saint_Gilles_Bruxelles_Belgium) et [wmZTH3](https://www.waymarking.com/waymarks/wmZTH3_Htel_de_ville_Saint_Gilles_Bruxelles_Capitale_Belgique) |
| Villa Empain, façades en granit poli | [Wikipédia](https://en.wikipedia.org/wiki/Villa_Empain) | [Wikipédia](https://en.wikipedia.org/wiki/Villa_Empain) |
| Hôtel Tassel, colonnes en fer (NL) | [UNESCO, élément 1005-001](https://whc.unesco.org/en/list/1005/maps) ; Waymarking à 31 m | [Wikiwand](https://www.wikiwand.com/en/articles/Hotel_Tassel), UNESCO |
| Église de la Sainte-Trinité, façade de l'église des Augustins (NL) | [Waymarking WMMVBP](https://www.waymarking.com/waymarks/WMMVBP_glise_de_la_Sainte_Trinit_Brussels_Belgium) ; une seule source | [Wikipédia](https://en.wikipedia.org/wiki/Temple_of_the_Augustinians,_Brussels), Waymarking (construction 1895-1908) |
| Maison et atelier Horta (NL) | [UNESCO, élément 1005-004](https://whc.unesco.org/en/list/1005/maps) ; Waymarking à 34 m | [Waymarking WMF7E8](https://www.waymarking.com/waymarks/WMF7E8_Maison_Atelier_Horta_Rue_Amricaine_25_Brussels), [Wikipédia](https://en.wikipedia.org/wiki/Horta_Museum) |

Écartés : mémorial de guerre d'Ixelles (Edith Cavell sur la liste des noms : une seule source de coordonnées, peut-être arrondie ; à remettre après contrôle sur une carte), monument De Coster (coordonnées arrondies, emplacement contradictoire), prison de Saint-Gilles (point au centre d'un très grand site), œuvres du campus VUB et statue de Verhaegen (aucune coordonnée par œuvre).

Le style de l'hôtel de ville de Saint-Gilles n'est pas cité dans le mystère : la note standard dit « néo-Renaissance flamande », Waymarking dit « française ». **Réglé le 14/12** : néo-Renaissance française (voir « Retouches du 14/12 » ci-dessous).

## Retouches du 14/12 (relecture du directeur après #78)

- **Hôtel Tassel** : la note standard ne dit plus « fer apparent », qui donnait la réponse du mystère voisin (34 m). Hashtag du mystère : `brussel` au lieu de `elsene`, l'adresse étant rue Paul-Émile Janson 6, 1000 Bruxelles ([visit.brussels](https://www.visit.brussels/nl/bezoekers/venue-details.Tassel-Huis.242038)).
- **Musée L** : « piliers en équerre », « on y voit un L », au lieu de « piliers en forme de L ».
- **Hôtel Hannon** (mystère FR et note NL) : commandée en 1902 ([Maison Hannon](https://maisonhannon.be/en/discover)), construite en 1903-1904 ([Wikipédia](https://en.wikipedia.org/wiki/H%C3%B4tel_Hannon) ; « construit en 1903 » selon la [commune de Saint-Gilles](https://stgilles.brussels/wp-content/uploads/2018/08/hotel_hannon_fr.pdf)).
- **Hôtel de ville de Saint-Gilles** : granit rose des Vosges et classement en 1988 confirmés par une 2e source, le dossier pédagogique d'urban.brussels ([Erfgoedklassen](https://www.erfgoedklassen.brussels/wp-content/uploads/2026/05/Het-stadhuis-van-Sint-Gillis-leraar.pdf)). Le même dossier tranche le style : **néo-Renaissance française** (Dumont voulait éviter le néo-flamand, déjà très présent à Bruxelles), comme Waymarking. La note standard est corrigée ; Wikipédia (EN) dit « néo-flamande ».
- **Main au diplôme** : Gigi Warny, 1995, confirmé par [Wikipédia (Gigi Warny)](https://fr.wikipedia.org/wiki/Gigi_Warny) et [Statues Quo](https://statuesquo.blogspot.com/2019/06/la-main-au-diplome.html). Texte inchangé.
- **Léon et Valérie** : Gigi Warny, installés en 1984, autour d'un livre ouvert, confirmé par [le MEF](https://lemef.be/fontaine/leon-et-valerie/) et [Wikipédia (Gigi Warny)](https://fr.wikipedia.org/wiki/Gigi_Warny). Texte inchangé.

## Retouches du 16/12 (directeur)

- **Maison Horta** : la note standard et la capsule ne disent plus « atelier », qui donnait la réponse du mystère NL voisin (« zijn atelier », à environ 67 m).
- **Hôtel Hannon** (note NL) : « (1903-1904) » au lieu de « (gebouwd in 1903-1904), gebouwd voor », qui répétait « gebouwd ».
