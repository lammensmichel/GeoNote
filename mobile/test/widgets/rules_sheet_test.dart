import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/config/contact.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/l10n/error_messages.dart';
import 'package:geonote/services/api_service.dart';
import 'package:geonote/widgets/rules_sheet.dart';

import 'test_helpers.dart';

/// Ouvre le volet depuis un bouton et garde ce qu'il renvoie.
class _Opener extends StatelessWidget {
  final Future<void> Function()? onAccept;
  final void Function(bool?) onResult;

  const _Opener({required this.onResult, this.onAccept});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async => onResult(await showRulesSheet(context, onAccept: onAccept)),
          child: const Text('ouvrir'),
        ),
      ),
    );
  }
}

Future<void> _open(WidgetTester tester, Widget opener, {Locale locale = const Locale('fr')}) async {
  usePhoneSize(tester);
  await tester.pumpWidget(wrap(opener, locale: locale));
  await tester.tap(find.text('ouvrir'));
  await tester.pumpAndSettle();
}

void main() {
  test('même version que le serveur (model.RulesVersion)', () {
    final go = File('../backend/internal/model/user.go').readAsStringSync();
    final match = RegExp(r'const RulesVersion = "([^"]+)"').firstMatch(go);
    expect(match, isNotNull);
    expect(kRulesVersion, match!.group(1));
  });

  test('adresse de contact = celle des textes légaux', () {
    for (final lang in ['fr', 'nl', 'en']) {
      expect(File('assets/legal/terms.$lang.md').readAsStringSync(), contains(kContactEmail), reason: lang);
    }
  });

  testWidgets("J'accepte : l'accord est enregistré puis le volet renvoie vrai", (tester) async {
    var calls = 0;
    bool? result;
    await _open(
      tester,
      _Opener(onAccept: () async => calls++, onResult: (r) => result = r),
    );

    expect(find.text('Les règles de GeoNote'), findsOneWidget);
    // Information obligatoire : refus automatique avant publication.
    expect(find.textContaining('filtre automatique'), findsOneWidget);
    expect(find.textContaining(kContactEmail), findsOneWidget);

    await tester.tap(find.text("J'accepte les règles"));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(result, isTrue);
    expect(find.text('Les règles de GeoNote'), findsNothing);
  });

  testWidgets('Plus tard : rien enregistré, le volet renvoie faux', (tester) async {
    var calls = 0;
    bool? result;
    await _open(tester, _Opener(onAccept: () async => calls++, onResult: (r) => result = r));

    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(calls, 0);
    expect(result, isFalse);
  });

  testWidgets("échec de l'enregistrement : message et volet toujours ouvert", (tester) async {
    bool? result = true;
    await _open(
      tester,
      _Opener(
        onAccept: () async => throw const ApiException('x', statusCode: 500, code: 'RULES_ERROR'),
        onResult: (r) => result = r,
      ),
    );

    await tester.tap(find.text("J'accepte les règles"));
    await tester.pumpAndSettle();
    expect(find.text("L'accord n'a pas pu être enregistré. Réessayez."), findsOneWidget);
    expect(find.text('Les règles de GeoNote'), findsOneWidget);
    expect(result, isTrue, reason: 'pas encore de résultat');
  });

  testWidgets('depuis Réglages : lecture seule, bouton Fermer', (tester) async {
    await _open(tester, _Opener(onResult: (_) {}));
    expect(find.text("J'accepte les règles"), findsNothing);
    expect(find.text('Plus tard'), findsNothing);
    await tester.tap(find.text('Fermer'));
    await tester.pumpAndSettle();
    expect(find.text('Les règles de GeoNote'), findsNothing);
  });

  for (final lang in ['nl', 'en']) {
    testWidgets('5 règles traduites ($lang)', (tester) async {
      final t = lookupAppLocalizations(Locale(lang));
      await _open(tester, _Opener(onAccept: () async {}, onResult: (_) {}), locale: Locale(lang));
      for (final rule in [
        t.rulesTitle,
        t.rulesItemRespect,
        t.rulesItemPrivacy,
        t.rulesItemSafety,
        t.rulesItemSpam,
        t.rulesItemPlace,
        t.rulesAutomatic,
        t.rulesAccept,
      ]) {
        expect(find.text(rule), findsOneWidget, reason: rule);
      }
    });
  }

  testWidgets('sans compte chargé : les règles sont montrées', (tester) async {
    usePhoneSize(tester);
    bool? result;
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Scaffold(
        body: ElevatedButton(
          onPressed: () async => result = await ensureRulesAccepted(context),
          child: const Text('publier'),
        ),
      ),
    )));
    await tester.tap(find.text('publier'));
    await tester.pumpAndSettle();
    expect(find.text('Les règles de GeoNote'), findsOneWidget);
    await tester.tap(find.text('Plus tard'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  test('erreurs du serveur traduites, jamais son texte', () {
    final en = lookupAppLocalizations(const Locale('en'));
    for (final code in ['RULES_NOT_ACCEPTED', 'RULES_OUTDATED']) {
      expect(apiErrorMessage(en, ApiException('texte serveur', statusCode: 403, code: code)), en.errorRulesNotAccepted);
    }
  });
}
