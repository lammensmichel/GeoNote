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

Écrans traduits pour l'instant : Bienvenue, boutons de connexion, barre du bas, Réglages, Langue et « Conditions et confidentialité » (le texte légal lui-même vient de `assets/legal/` et s'ouvre dans la langue de l'appli). Les autres suivent dans les PR suivantes du ticket #3.
