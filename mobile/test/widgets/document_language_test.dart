import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/services/document_language.dart';
import 'package:geonote/widgets/document_language.dart';

void main() {
  Widget app(Locale locale, List<String> applied) => MaterialApp(
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => DocumentLanguage(
          apply: applied.add,
          child: child ?? const SizedBox.shrink(),
        ),
        home: const Text('accueil'),
      );

  testWidgets('<html lang> suit la langue affichee', (tester) async {
    final applied = <String>[];

    await tester.pumpWidget(app(const Locale('nl'), applied));
    expect(find.text('accueil'), findsOneWidget);
    expect(applied, ['nl']);

    // Meme langue : rien de reecrit.
    await tester.pumpWidget(app(const Locale('nl'), applied));
    expect(applied, ['nl']);

    await tester.pumpWidget(app(const Locale('en'), applied));
    await tester.pumpAndSettle();
    expect(applied, ['nl', 'en']);
  });

  test('hors du web, ecrire la langue ne fait rien', () {
    expect(() => setDocumentLanguage('fr'), returnsNormally);
  });
}
