# Textes légaux

**Statut : version 2026-12 (18/12/2026)**, points tranchés par le directeur et
Michel le 18/12 (PR #48). Pas encore relus par un juriste : relecture prévue
après les premiers revenus. Le néerlandais est **relu automatiquement** (par un
agent), pas encore par un néerlandophone (#64).

## Où sont les textes

Les textes sont rangés dans l'appli, pour qu'il n'y ait qu'une seule copie :

| Texte | FR | NL | EN |
|---|---|---|---|
| Politique de confidentialité | [privacy.fr.md](../../mobile/assets/legal/privacy.fr.md) | [privacy.nl.md](../../mobile/assets/legal/privacy.nl.md) | [privacy.en.md](../../mobile/assets/legal/privacy.en.md) |
| Conditions d'utilisation | [terms.fr.md](../../mobile/assets/legal/terms.fr.md) | [terms.nl.md](../../mobile/assets/legal/terms.nl.md) | [terms.en.md](../../mobile/assets/legal/terms.en.md) |

L'appli les affiche dans l'écran « Conditions et confidentialité »
(`mobile/lib/screens/legal_screen.dart`), ouvert depuis :
- la phrase « En continuant, vous acceptez… » de l'écran Bienvenue ;
- le lien sous les cases de consentement (inscription par e-mail et par Google) ;
- Moi → Réglages → « Conditions et confidentialité ».

Le site public (`backend/internal/site`, #8) les sert aussi à
`/{fr,nl,en}/confidentialite` et `/{fr,nl,en}/conditions`, à partir d'une
copie dans `backend/internal/site/legal/` (le serveur Vercel ne voit que le
dossier `backend`). `site/legal_test.go` refuse une copie différente : après
un changement ici, `cp mobile/assets/legal/*.md backend/internal/site/legal/`.

La liste d'attente du site (`beta_signups` : e-mail, ville, langue, date et
version de l'accord) n'est pas décrite dans ces textes : la page de
confidentialité du site y ajoute la partie « Liste d'attente »
(`backend/internal/site/legal/waitlist.{fr,nl,en}.md` : un seul e-mail le jour
du lancement, liste effacée après cet envoi, effacement sur demande, clé IP de
la limite gardée environ 5 minutes, ni cookie ni mesure d'audience). Son
consentement a sa propre version (`WaitlistPrivacyVersion`, 2026-12 depuis
cette partie). Promesse à tenir : effacer `beta_signups` après l'e-mail de
lancement.

Format : Markdown simple seulement (`#`, `##`, `- `, paragraphes). Pas de gras,
pas de liens : ni l'écran ni la page web ne les affichent.

## Ce que les brouillons décrivent (vérifié dans le code le 18/12/2026)

- Données de compte : `users` (nom d'utilisateur, e-mail, mot de passe haché ou
  identifiant Firebase, date et version du consentement, date de la case 16 ans).
- Contenus : messages avec position exacte, commentaires, j'aime, réactions,
  déverrouillages, séries, badges, signalements.
- Position : envoyée par l'appli quand elle est ouverte (pas de suivi en
  arrière-plan), pas d'historique en base. Elle passe dans l'adresse des
  requêtes (`/messages/nearby?lat=&lng=`), donc dans les journaux du serveur
  (`chimw.Logger`) et de Vercel, et en clé de cache Redis arrondie (~110 m, 10 s).
- Adresse IP : limitation des abus dans Redis (quelques secondes), journaux Vercel.
- Prestataires : Vercel, Neon, Upstash, Google (Firebase est initialisé pour
  tous les visiteurs web, et Flutter web charge CanvasKit et la police Roboto
  depuis gstatic.com), tuiles OpenStreetMap (chargées directement par l'appareil).
- Public : messages publics, commentaires, profil, classement, recherche par
  nom d'utilisateur.
- Messages sponsorisés (#6) : marqués « sponsorisé », choisis seulement selon
  la zone de la carte (campagnes par rayon), jamais selon le profil.
- Blocages : `user_blocks` (qui bloque qui, et quand).
- Dépôt hors de sa position : appui long sur la carte, ou Grand-Place par
  défaut si la position est refusée. Les CGU n'interdisent que la triche
  (fausser le GPS), pas ce choix d'endroit.
- Suppression de compte : immédiate en base (`ON DELETE CASCADE`).
- Profil d'un autre utilisateur et recherche : seulement ses messages publics,
  visibles et révélés (PR #47).

Si le code change (nouvelle donnée, nouveau prestataire, publicité, notifications
push…), ces textes doivent changer aussi.

## Décisions du 18/12/2026 (directeur et Michel, PR #48)

1. **Éditeur** : « Michel Lammens », Belgique, contact
   geonote.belgique@gmail.com. Adresse et numéro d'entreprise ajoutés quand le
   statut sera choisi (#27).
2. **Conservation** : un message expiré est effacé, avec sa position, 30 jours
   après son expiration. Codé par la tâche de nettoyage de #4 : workflow
   quotidien `purge-expired-prod` (`docs/deploiement.md`, section 6). Les
   notes liées à une campagne sponsorisée sont gardées (dossier de
   l'annonceur).
3. **Hébergement** : aucune région n'est vérifiable dans le dépôt
   (`vercel.json` n'en fixe pas, les consoles Neon/Upstash ne sont pas
   documentées ici). Les textes disent donc que les prestataires peuvent
   traiter des données hors UE, avec les garanties du RGPD. Sauvegardes :
   l'historique Neon dure 30 jours au plus, quelle que soit l'offre
   (`docs/deploiement.md`, section 5). Journaux Vercel : « durée courte fixée
   par l'hébergeur ».
4. **Publicité** : on garde « pas de publicité basée sur votre profil » ; les
   sponsorisés sont ciblés par lieu seulement.
5. **Nom d'utilisateur Google** : l'utilisateur le choisit (décision du
   07/12). Codé (PR « pseudo choisi avec Google », #4) : l'API exige le pseudo
   à la création du compte et ne le fabrique plus à partir du nom Google.
6. **Messages masqués** : rien n'est promis (aucun outil de revue).
7. **Néerlandais** : relu par un agent indépendant ; reste à relire par un
   néerlandophone.
8. **Juriste** : après les premiers revenus.

Les points 2 et 5 décrivent ce que GeoNote fera au lancement : ils doivent
être codés avant l'ouverture publique.

Quand un texte change, changer ensemble `TermsVersion` dans
`backend/internal/model/user.go` et la ligne « Version » en tête des 6 textes
(vérifié par `model/terms_version_test.go`, qui refuse aussi les crochets
`[…]` oubliés), et décider s'il faut redemander l'accord des comptes
existants. Passage 2026-11 → 2026-12 : pas de nouvel accord demandé (appli pas
encore ouverte au public).
