import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/widgets/auth_buttons.dart';

import 'test_helpers.dart';

/// Ouvre le dialogue depuis un bouton et garde ce qu'il renvoie.
class _Opener extends StatelessWidget {
  final void Function(String?) onResult;
  final String? error;
  final bool consented;
  final String initialUsername;

  const _Opener({required this.onResult, this.error, this.consented = false, this.initialUsername = ''});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async => onResult(await showSignUpConsentDialog(
            context,
            initialUsername: initialUsername,
            error: error,
            consented: consented,
          )),
          child: const Text('ouvrir'),
        ),
      ),
    );
  }
}

FilledButton _createButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Créer mon compte'));

void main() {
  test('règle du pseudo = contrainte de la base', () {
    for (final ok in ['bob', 'Bob_42', 'a' * 30]) {
      expect(usernamePattern.hasMatch(ok), isTrue, reason: ok);
    }
    for (final ko in ['', 'ab', 'jean dupont', 'élise', 'a-b', 'a' * 31]) {
      expect(usernamePattern.hasMatch(ko), isFalse, reason: ko);
    }
  });

  testWidgets('pseudo choisi + deux cases avant de créer le compte', (tester) async {
    usePhoneSize(tester);
    String? result = 'pas encore';
    await tester.pumpWidget(wrap(_Opener(onResult: (r) => result = r)));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    // Champ vide : rien de prérempli (jamais le nom Google).
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    await tester.tap(find.text("J'ai 16 ans ou plus"));
    await tester.tap(find.text("J'accepte les conditions d'utilisation et la politique de confidentialité"));
    await tester.pump();
    expect(_createButton(tester).onPressed, isNull, reason: 'pas de pseudo');

    await tester.enterText(find.byType(TextField), 'Jean Dupont');
    await tester.pump();
    expect(find.text('3 à 30 lettres sans accent, chiffres ou _.'), findsOneWidget);
    expect(_createButton(tester).onPressed, isNull, reason: 'pseudo invalide');

    await tester.enterText(find.byType(TextField), ' promeneur_42 ');
    await tester.pump();
    expect(_createButton(tester).onPressed, isNotNull);
    await tester.tap(find.text('Créer mon compte'));
    await tester.pumpAndSettle();
    expect(result, 'promeneur_42');
  });

  testWidgets('pseudo déjà pris : message, pseudo et cases gardés', (tester) async {
    usePhoneSize(tester);
    String? result = 'pas encore';
    await tester.pumpWidget(wrap(_Opener(
      onResult: (r) => result = r,
      initialUsername: 'alice',
      error: 'Ce pseudo est déjà pris. Choisissez-en un autre.',
      consented: true,
    )));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();

    expect(find.text('Ce pseudo est déjà pris. Choisissez-en un autre.'), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'alice');

    await tester.enterText(find.byType(TextField), 'alice_2');
    await tester.pumpAndSettle(); // le message d'erreur disparait en fondu
    expect(find.text('Ce pseudo est déjà pris. Choisissez-en un autre.'), findsNothing);
    await tester.tap(find.text('Créer mon compte'));
    await tester.pumpAndSettle();
    expect(result, 'alice_2');
  });

  testWidgets('Annuler renvoie null', (tester) async {
    usePhoneSize(tester);
    String? result = 'pas encore';
    await tester.pumpWidget(wrap(_Opener(onResult: (r) => result = r)));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(result, isNull);
  });
}
