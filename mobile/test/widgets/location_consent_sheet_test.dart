import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/widgets/location_consent_sheet.dart';

import 'test_helpers.dart';

class _Opener extends StatelessWidget {
  final void Function(bool?) onResult;

  const _Opener({required this.onResult});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: ElevatedButton(
          onPressed: () async => onResult(await showLocationConsentSheet(context)),
          child: const Text('ouvrir'),
        ),
      ),
    );
  }
}

/// Volet « Votre position » (#4).
void main() {
  Future<List<bool?>> open(WidgetTester tester, {Locale locale = const Locale('fr')}) async {
    final results = <bool?>[];
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(_Opener(onResult: results.add), locale: locale));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    return results;
  }

  testWidgets('dit a quoi sert la position avant la question du systeme', (tester) async {
    await open(tester);
    final t = await AppLocalizations.delegate.load(const Locale('fr'));
    for (final text in [
      t.locationConsentTitle,
      t.locationConsentIntro,
      t.locationConsentForeground,
      t.locationConsentNote,
      t.locationConsentWithdraw,
      t.locationConsentAllow,
      t.locationConsentLater,
      t.locationConsentLaterHint,
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
  });

  testWidgets('« Autoriser la position » renvoie vrai', (tester) async {
    final results = await open(tester);
    await tester.tap(find.text('Autoriser la position'));
    await tester.pumpAndSettle();
    expect(results, [true]);
  });

  testWidgets('« Pas maintenant » renvoie faux', (tester) async {
    final results = await open(tester);
    await tester.tap(find.text('Pas maintenant'));
    await tester.pumpAndSettle();
    expect(results, [false]);
  });

  for (final lang in ['nl', 'en']) {
    testWidgets('$lang : le volet tient sur un telephone', (tester) async {
      await open(tester, locale: Locale(lang));
      final t = await AppLocalizations.delegate.load(Locale(lang));
      expect(find.text(t.locationConsentAllow), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
