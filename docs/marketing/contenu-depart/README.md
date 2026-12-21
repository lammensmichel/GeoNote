# Contenu de départ — fichiers d'import (ticket #18)

Messages publiés par le compte officiel **GeoNote** au lancement, pour que la carte ne soit pas vide. Ils seront importés avec l'outil `backend/cmd/seedcontent` (ticket #10). Aucun faux utilisateur : tout est signé GeoNote.

## Fichiers

| Fichier | Messages | Standard | Mystère | Capsule | Langues |
| --- | --- | --- | --- | --- | --- |
| `bruxelles.csv` (Ixelles, Saint-Gilles, ULB/VUB) | 40 | 22 | 13 | 5 | FR 29, NL 11 |
| `louvain-la-neuve.csv` | 35 | 24 | 7 | 4 | FR 30, NL 3, EN 2 |
| `liege.csv` | 29 | 18 | 6 | 5 | FR 24, NL 3, EN 2 |
| `namur.csv` | 33 | 23 | 8 | 2 | FR 27, NL 4, EN 2 |
| `gent.csv` | 43 | 27 | 11 | 5 | NL 39, EN 4 |
| `leuven.csv` | 44 | 27 | 12 | 5 | NL 36, EN 5, FR 3 |
| **Total** | **224** | **141** | **57** | **26** | |

Gand et Leuven sont ajoutés le 21/12 (voir la section « Gand et Leuven (21/12) »). Ils ne sont pas dans la migration 016 : leur import en production demande une nouvelle migration de données (`seedcontent -emit-sql`, agent dev).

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

## Gand et Leuven (21/12)

Décision du directeur du 18/12 (#64) : le néerlandais est relu par un sous-agent indépendant, sans attendre un relecteur humain. Ensuite, le contenu de Gand et de Leuven peut être importé. Source : le document de travail privé (92 messages validés le 01/12), avec une source par fait et par position.

### Ce qui change par rapport au document de travail

- **Mystères de Gand : positions recontrôlées** (même règle que le 09/12 : objet à moins d'environ 30 m du point selon une source publique ; mapcarta/OSM, Wikipédia, komoot, ADAC, Waymarking, hmdb).
  - Gardés : Belfort, Mammelokker, Sint-Michielsbrug, Stadhuis, Dulle Griet, Sint-Jacobskerk, Sint-Niklaaskerk, Rabot.
  - Corrigés : Tolhuisje, Graslei 11 → 51.05472, 3.72102 (l'ancien point était à 61 m, [aroundus](https://aroundus.com/p/6049440-tolhuisje)) ; statue de Jacob van Artevelde → 51.05693, 3.72553 (56 m ; [komoot](https://www.komoot.com/highlight/5338055) et [ADAC](https://maps.adac.de/poi/statue-jacob-van-artevelde-gent) concordent à 11 m) ; Donkere Poort → 51.05940, 3.71519 (51 m ; une seule source, [komoot](https://www.komoot.com/highlight/2953725)).
  - Mis dans `a-relever/` (3) : chênes du Sint-Pietersplein et poème « Een kus op de Kouter » (aucune position pour l'objet lui-même ; le poème est au coin Zonnestraat/Korte Meer, d'après [Cultuur Gent](https://cultuur.stad.gent/en/street-art/leaf-falls-kiss-kouter)), Boekentoren (les sources diffèrent de 30 à 86 m).
  - Retiré : la ligne méridienne de l'Aula. Elle est à l'intérieur, dans le péristyle ([UGent](https://www.ugent.be/nl/univgent/geschiedenis/aula)), et l'Aula est fermée pour rénovation jusqu'en 2027 ([Visit Gent](https://visit.gent.be/fr/gentcongres/aula-ugent)).
- **Mystères de Leuven** : positions OpenStreetMap (via mapcarta) ou komoot, déjà notées objet par objet dans le document de travail. Aucun changement.
- **Réponses données par une note voisine** (comme pour Tassel et Horta) :
  - Vrijdagmarkt : la note standard ne nomme plus Jacob van Artevelde (réponse du mystère de la statue).
  - Sint-Niklaaskerk : la note standard ne parle plus de la pierre de Tournai (réponse du mystère).
  - Stadhuis (EN) : la note ne donne plus les deux ailes et leurs dates (réponse du mystère).
  - Totem (Ladeuzeplein) : la note standard ne dit plus « juweelkever » ni « 23 meter ».
  - Beiaard de la bibliothèque : la note ne donne plus le nombre 48 (réponse du mystère de l'horloge).
  - Sint-Janspomp : le texte révélé ne donne plus l'année de la Collegepomp (autre mystère).
- **Faits retirés ou corrigés** après la relecture :
  - Artevelde : tué en 1345, mais pas forcément sur la Vrijdagmarkt (plusieurs sources le situent chez lui, au Paddenhoek). « Op dit plein vermoord » est retiré de la note et du mystère, et l'accroche est réécrite.
  - Draak van het Belfort : « gemaakt in 1377-78 en in 1377 op de toren gezet » se contredisait. Remplacé par « al sinds de 14de eeuw ».
  - Belfort : date de la cloche Roeland retirée (1325 ou 1314 selon les sources).
  - Rabot : « Maximilien avait pris Gand en 1488 » retiré (non confirmé), dans la note et dans le mystère.
  - Stadhuis : la façade Renaissance donne sur la Botermarkt, pas sur la Poeljemarkt.
  - Sint-Pietersplein : « hors des anciens remparts » retiré (douteux).
  - Kouter : « le plus vieux marché de Flandre » retiré (contredisait la Vrijdagmarkt, 1199).
  - Gravensteen 1949 : « Gentse studenten » au lieu de « UGent-studenten » (la UGent s'appelait alors Rijksuniversiteit Gent).
  - Totem : année retirée (« 2004 » ne collait pas avec « 575 ans », soit 2000) ; la note dit seulement « ter gelegenheid van 575 jaar universiteit ».
  - Oude Markt : « première enceinte en pierre en 1150 » retiré (contredisait la note du Stadspark, 1190-1235).
  - Vaartkom : « 2 francs par jour » retiré (le franc n'existait pas en 1750).
  - Omloop Het Nieuwsblad : départ « à Gand », pas « au Kuipke » (le lieu exact n'est pas publié). Date du 27/02/2027 confirmée ([Domestique](https://www.domestiquecycling.com/en/cycling-races/omloop-nieuwsblad/2027/)) ; Gand ville de départ de 2026 à 2031 ([Stad Gent](https://stad.gent/nl/sport/nieuws-evenementen/omloop-het-nieuwsblad-vertrekt-ook-komende-zes-jaar-gent)).
  - Halfvastenfoor : du 27/02 au 21/03/2027, plus de 80 attractions, confirmé ([Stad Gent](https://stad.gent/nl/cultuur-vrije-tijd/evenementen-van-de-stad-gent/halfvastenfoor-kermisplezier-voor-jong-en-oud)).
  - Faits datés retirés, car ces messages n'expirent pas : stadhuis de Leuven fermé jusqu'en 2029, Sint-Michielskerk fermée jusqu'au 31/03/2027, horaires et réouverture de la Sint-Pieterskerk, molen de l'Abdij van Park, règles d'accès de la Kruidtuin et de la Dwaaltuin.
  - « Volgens Wikipedia » retiré de deux textes (Sint-Janspomp, Universiteitshal).
- **Format** : mystères en « Raadsel: … Antwoord: … » (EN : « Riddle: … Answer: … ») ; messages au même point décalés d'environ 4 m vers le nord.

### Relecture du néerlandais (sous-agent indépendant, 21/12)

21 corrections appliquées, sans changer de fait : accords (« Hier vinden … plaats », « noemt ze »), calques du français ou de l'anglais (« opende als velodroom », « opende zijn eerste deel », « ontworpen door » en fin de phrase, « voor 575 jaar », « Tram … en go »), mots de Flandre (« vuilbak » au lieu de « vuilnisbak »), majuscule de « Vrijdagmarkt », article de « Het Geeraard de Duivelsteen », ordre des mots (Rabot, Artevelde), « staat bekend als » pour la « langste toog », « Evenveel als », « Sinds de opfrissing », « 17de-eeuws en in baksteen », « met een zilveren spade ». Verdict du relecteur : bon néerlandais, naturel pour des étudiants flamands. Une relecture humaine par un ambassadeur flamand (#19) reste un bonus.

### Avant l'import

- Nouvelle migration de données pour Gand et Leuven (016 ne se modifie pas) : agent dev.
- Les 3 nouveaux points de Gand à une seule source (Tolhuisje, Donkere Poort) peuvent être confirmés sur place par un ambassadeur, sans bloquer l'import.

## Retouches du 21/12 (relecture du directeur sur #99)

- **Mystère des pierres de la bibliothèque de Leuven** : mis dans `a-relever/`. La question et l'accroche donnaient la réponse, et la capsule EN du 4 juillet aussi, à 4 m. L'énigme sera réécrite sur place, autour d'un nom précis gravé dans le mur ; aucune source ne donne un nom vérifiable et son emplacement. La phrase « Look for the American schools… » est retirée de la capsule.
- **Kotmadam** : le nom de la marraine (une particulière) est retiré.
- **Gentse Feesten 2027** : du 16 au 25 juillet 2027, d'après la [Stad Gent](https://gentsefeesten.stad.gent/nl/nieuws/noteer-alvast-gentse-feesten-2027-vinden-plaats-van-16-tot-25-juli).
- **Totem** : la condamnation de Jan Fabre n'est plus citée, car la note n'expire jamais.
- **Belfort** : patrimoine mondial de l'UNESCO depuis 1999 avec d'autres beffrois belges ; des beffrois français ont été ajoutés en 2005 ([Wikipédia](https://wikiwand.com/EN/Belfries_of_Belgium_and_France), [UNESCO](https://whc.unesco.org/en/list/943/documents)).
- **Sint-Michielsbrug, non changé** : le directeur propose de demander « ce que tient la statue », mais aucune source ouverte ne le décrit. Le mystère reste tel quel : il faut déjà trouver la statue sur le pont. On le réécrira sur place si besoin.
