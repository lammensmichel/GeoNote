import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/widgets/auth_buttons.dart';
import 'package:geonote/widgets/create_sheet.dart';
import 'package:latlong2/latlong.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('volet « Connectez-vous pour… » avec les boutons de Bienvenue', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showSignInSheet(context, reason: SignInReason.publish),
          child: const Text('ouvrir'),
        ),
      ),
    )));

    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    expect(find.text('Connectez-vous pour publier une note'), findsOneWidget);
    expect(find.text('Continuer avec Apple'), findsOneWidget);
    expect(find.text('Continuer avec un e-mail'), findsOneWidget);

    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(find.text('Connectez-vous pour publier une note'), findsNothing);
  });

  testWidgets('volet Écrire : Annuler / Publier, compteur, visibilité', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(
      body: CreateSheet(position: const LatLng(50.8467, 4.3525), onCreated: () {}),
    )));
    await tester.pump();

    expect(find.text('Nouvelle note'), findsOneWidget);
    expect(find.text('Annuler'), findsOneWidget);
    expect(find.text('Qui peut la voir'), findsOneWidget);
    expect(find.text('Tout le monde'), findsOneWidget);
    expect(find.text('0 / 500'), findsOneWidget);

    FilledButton publish() => tester.widget<FilledButton>(find.ancestor(
          of: find.text('Publier'),
          matching: find.byType(FilledButton),
        ));
    expect(publish().onPressed, isNull);

    await tester.enterText(find.byType(TextField), 'Café ouvert');
    await tester.pump();
    // « é » compte pour 2 octets, comme pour le serveur.
    expect(find.text('12 / 500'), findsOneWidget);
    expect(publish().onPressed, isNotNull);

    await tester.tap(find.text('Sujet'));
    await tester.pump();
    expect(find.text('Café ouvert #'), findsOneWidget);
  });

  testWidgets('volet Écrire en anglais et en néerlandais', (tester) async {
    usePhoneSize(tester);
    for (final (lang, title, publish, who, everyone) in [
      ('en', 'New note', 'Post', 'Who can see it', 'Everyone'),
      ('nl', 'Nieuwe notitie', 'Plaatsen', 'Wie kan ze zien', 'Iedereen'),
    ]) {
      await tester.pumpWidget(wrap(
        Scaffold(body: CreateSheet(position: const LatLng(50.8467, 4.3525), onCreated: () {})),
        locale: Locale(lang),
      ));
      await tester.pump();
      expect(find.text(title), findsOneWidget, reason: lang);
      expect(find.text(publish), findsOneWidget, reason: lang);
      expect(find.text(who), findsOneWidget, reason: lang);
      expect(find.text(everyone), findsOneWidget, reason: lang);
      expect(find.text('Nouvelle note'), findsNothing, reason: lang);
      // Nouvel arbre pour la langue suivante.
      await tester.pumpWidget(const SizedBox());
    }
  });

  test('coordonnées et date d\'ouverture selon la langue', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    final nl = lookupAppLocalizations(const Locale('nl'));
    final en = lookupAppLocalizations(const Locale('en'));
    const p = LatLng(50.8467, 4.3525);
    expect(coordsLabel(p, 'fr'), '50,8467, 4,3525');
    expect(coordsLabel(p, 'nl'), '50,8467, 4,3525');
    expect(coordsLabel(p, 'en'), '50.8467, 4.3525');

    final d = DateTime(2026, 12, 24, 9, 5);
    expect(capsuleOpeningLabel(fr, d), 'le 24/12/2026 à 09:05');
    expect(capsuleOpeningLabel(nl, d), '24/12/2026 om 09:05');
    expect(capsuleOpeningLabel(en, d), '24/12/2026 at 09:05');
    expect(en.createLengthSemantics(12, 500), '12 of 500 characters');
  });
}
