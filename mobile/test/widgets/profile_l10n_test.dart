import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/screens/profile_screen.dart';
import 'package:geonote/widgets/report_dialog.dart';

import 'test_helpers.dart';

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));
  final nl = lookupAppLocalizations(const Locale('nl'));

  test('badges : un nom par badge, dans chaque langue', () {
    const types = [
      'first_post',
      'explorer_5',
      'explorer_10',
      'explorer_25',
      'streak_3',
      'streak_7',
      'streak_30',
      'mystery_hunter_5',
      'mystery_hunter_25',
      'capsule_creator',
      'local_legend',
    ];
    for (final t in [fr, nl, en]) {
      final names = {for (final type in types) badgeLabel(t, type).$1};
      expect(names, hasLength(types.length), reason: t.localeName);
    }
    expect(badgeLabel(en, 'streak_7').$1, '7-day streak');
    expect(badgeLabel(nl, 'streak_30').$1, 'Reeks van 30 dagen');
    // Type inconnu : le code reste visible.
    expect(badgeLabel(en, 'new_badge').$1, 'new_badge');
  });

  test('series : singulier et pluriel', () {
    expect(fr.badgesDays(0), '0 jour');
    expect(fr.badgesDays(1), '1 jour');
    expect(fr.badgesDays(4), '4 jours');
    expect(en.badgesDays(1), '1 day');
    expect(en.badgesDays(2), '2 days');
    expect(nl.badgesDays(1), '1 dag');
    expect(en.profileNoteLikes(1), '1 like');
    expect(fr.profileNoteLikes(3), "3 j'aime");
  });

  testWidgets('profil hors connexion en neerlandais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const ProfileScreen(), locale: const Locale('nl')));
    await tester.pumpAndSettle();
    expect(find.text('Meld je aan om je profiel te zien'), findsOneWidget);
  });

  testWidgets('signalement en anglais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showReportDialog(context, 'm1'),
            child: const Text('open'),
          ),
        ),
      ),
      locale: const Locale('en'),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();

    expect(find.text('Report this note'), findsOneWidget);
    expect(find.text('Harassment'), findsOneWidget);
    expect(find.text('Details (optional)'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Report this note'), findsNothing);
  });

  testWidgets('suppression d une note en anglais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => confirmDeleteNote(context),
            child: const Text('open'),
          ),
        ),
      ),
      locale: const Locale('en'),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Delete this note?'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
  });
}
