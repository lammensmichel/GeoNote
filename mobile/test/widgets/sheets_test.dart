import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
