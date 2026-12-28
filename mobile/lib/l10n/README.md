# Traductions (FR / NL / EN)

- `app_fr.arb` est la référence : toute nouvelle clé s'ajoute d'abord ici, puis dans `app_nl.arb` et `app_en.arb` (mêmes clés partout, vérifié par `test/l10n/arb_test.dart`).
- Dans le code : `final t = AppLocalizations.of(context);` puis `t.navMap` (import `package:geonote/l10n/app_localizations.dart`).
- Le code Dart est généré par `flutter gen-l10n` (non versionné).
- Langue : celle du téléphone (fr, nl ou en ; sinon anglais), ou celle choisie dans Moi → Réglages → Langue (`LocaleProvider`, gardée sur l'appareil).

## État

| Langue | État |
|---|---|
| Français | Référence |
| English | Complet pour les écrans traduits |
| Nederlands | **À relire** par un néerlandophone (#64). Tutoiement (« je »), « notitie » pour une note : à confirmer à la relecture. |

Écrans traduits pour l'instant : Bienvenue, boutons de connexion et leurs erreurs (Google et API, `l10n/error_messages.dart` : le texte français du serveur n'est jamais affiché), connexion et inscription par e-mail, volet « Connectez-vous pour… », barre du bas, Réglages, Langue, « Conditions et confidentialité » (le texte légal lui-même vient de `assets/legal/` et s'ouvre dans la langue de l'appli), onglet Moi (profil, série et badges, suppression du compte), signalement et suppression d'une note, onglet Activité (classement local), volet Écrire (types de note, visibilité, date d'ouverture d'une capsule « 24/12/2026 à 14:05 »), fiche d'une note (menu « … », mystère à ouvrir, réactions, commentaires), carte d'une note dans « Autour », blocage et liste des personnes bloquées. Les erreurs de l'API hors connexion passent par `apiErrorMessage` (même fichier) : publier, ouvrir un mystère, signaler, supprimer son compte, et un commentaire refusé par les règles (`CONTENT_NOT_ALLOWED`, `CONTACT_NOT_ALLOWED`, #88). Dates et ligne d'infos des notes (`widgets/ui.dart`) : « il y a 12 min », « à 1,2 km », « expire dans 5h », compte à rebours des capsules (« 3j 4h », NL « 3d 4u »), « novembre 2026 » (noms de mois d'`intl`, `DateFormat.yMMMM`). Ces fonctions prennent `AppLocalizations t` en premier paramètre. Restent l'écran Autour et le texte de partage d'une note, dans les PR suivantes du ticket #3.
