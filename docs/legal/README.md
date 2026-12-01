# Textes légaux — brouillons

**Statut : brouillon, à relire et valider par Michel avant le lancement public.**
Les textes définitifs sont une décision de Michel (et idéalement d'un juriste).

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
- Profil → Réglages → « Conditions et confidentialité ».

Format : Markdown simple seulement (`#`, `##`, `- `, paragraphes). Pas de gras,
pas de liens : l'écran ne les affiche pas. La page web (#8) pourra reprendre
les mêmes fichiers.

## Ce que les brouillons décrivent (vérifié dans le code le 01/12/2026)

- Données de compte : `users` (nom d'utilisateur, e-mail, mot de passe haché ou
  identifiant Firebase, date et version du consentement, date de la case 16 ans).
- Contenus : messages avec position exacte, commentaires, j'aime, réactions,
  déverrouillages, séries, badges, signalements.
- Position : envoyée par l'appli quand elle est ouverte (pas de suivi en
  arrière-plan), pas d'historique en base. Elle passe dans l'adresse des
  requêtes (`/messages/nearby?lat=&lng=`), donc dans les journaux du serveur
  (`chimw.Logger`) et de Vercel, et en clé de cache Redis arrondie (~110 m, 10 s).
- Adresse IP : limitation des abus dans Redis (quelques minutes), journaux Vercel.
- Prestataires : Vercel, Neon, Upstash, Google Firebase (connexion Google),
  tuiles OpenStreetMap (chargées directement par l'appareil).
- Suppression de compte : immédiate en base (`ON DELETE CASCADE`).

Si le code change (nouvelle donnée, nouveau prestataire, publicité, notifications
push…), ces textes doivent changer aussi.

## À compléter ou décider par Michel avant le lancement

1. **Identité de l'éditeur** : nom ou société, adresse, numéro d'entreprise,
   e-mail de contact (crochets `[…]` dans les 6 textes). Dépend du statut (#27).
   Ne pas mettre d'adresse privée sans y avoir réfléchi : le texte est public.
2. **Durée de conservation** des messages expirés (aujourd'hui ils restent en
   base, seulement cachés). Le ticket #4 prévoit une tâche de nettoyage : la
   durée choisie doit être écrite ici et dans le code.
3. **Régions d'hébergement** de Neon, Upstash et Vercel (consoles), et durée
   des journaux et des sauvegardes (voir #2).
4. **Promesse « pas de publicité basée sur votre profil »** : à garder seulement
   si les messages sponsorisés (#6, #7) restent ciblés par lieu, pas par profil.
5. **Relecture du néerlandais** par un néerlandophone (comme #18, #22).
6. **Relecture juridique** si possible (RGPD, droit de la consommation, DSA
   pour la modération).

Quand les textes deviennent définitifs, changer `TermsVersion` dans
`backend/internal/model/user.go` et la ligne « version » en tête des textes, et
décider s'il faut redemander l'accord des comptes existants.
