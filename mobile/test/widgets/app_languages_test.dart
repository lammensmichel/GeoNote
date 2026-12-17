import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/providers/locale_provider.dart';
import 'package:geonote/screens/welcome_screen.dart';
import 'package:geonote/widgets/language_sheet.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'test_helpers.dart';

void main() {
  // L'ecran Bienvenue s'affiche dans les 3 langues.
  const expected = {
    'fr': ['Continuer avec Google', "Regarder d'abord, sans compte"],
    'nl': ['Doorgaan met Google', 'Eerst rondkijken, zonder account'],
    'en': ['Continue with Google', 'Look around first, no account'],
  };

  for (final entry in expected.entries) {
    testWidgets('Bienvenue en ${entry.key}', (tester) async {
      usePhoneSize(tester);
      await tester.pumpWidget(wrap(const WelcomeScreen(), locale: Locale(entry.key)));
      await tester.pumpAndSettle();

      for (final text in entry.value) {
        expect(find.text(text), findsOneWidget, reason: text);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('le volet Langue change la langue et la garde', (tester) async {
    usePhoneSize(tester);
    SharedPreferences.setMockInitialValues({});
    final language = LocaleProvider();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: language,
        child: Consumer<LocaleProvider>(
          builder: (context, lang, _) => MaterialApp(
            locale: lang.locale ?? const Locale('fr'),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: Builder(
                builder: (context) => Column(
                  children: [
                    Text('titre ${AppLocalizations.of(context).settingsTitle}'),
                    TextButton(
                      onPressed: () => showLanguageSheet(context),
                      child: Text('ouvrir ${currentLanguageName(context)}'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    expect(find.text('titre Réglages'), findsOneWidget);
    expect(find.text('ouvrir Français'), findsOneWidget);

    await tester.tap(find.text('ouvrir Français'));
    await tester.pumpAndSettle();
    expect(find.text('Langue du téléphone'), findsOneWidget);
    expect(find.text('Nederlands'), findsOneWidget);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('titre Settings'), findsOneWidget);
    expect(find.text('ouvrir English'), findsOneWidget);
    expect(language.locale, const Locale('en'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(LocaleProvider.prefsKey), 'en');
  });
}
