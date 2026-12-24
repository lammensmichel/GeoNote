import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/providers/messages_provider.dart';
import 'package:geonote/screens/feed_screen.dart';
import 'package:geonote/widgets/note_gone_dialog.dart';

import '../widgets/test_helpers.dart';

/// Onglet Autour, recherche et « Cette note a disparu » traduits (ticket #3).
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final nl = lookupAppLocalizations(const Locale('nl'));
  final en = lookupAppLocalizations(const Locale('en'));

  test('nombre de résultats : singulier et pluriel', () {
    expect(fr.searchResults(0), '0 résultat');
    expect(fr.searchResults(1), '1 résultat');
    expect(fr.searchResults(3), '3 résultats');
    expect(nl.searchResults(1), '1 resultaat');
    expect(nl.searchResults(2), '2 resultaten');
    expect(en.searchResults(1), '1 result');
    expect(en.searchResults(4), '4 results');
    expect(fr.searchPeople(2), '2 personnes');
    expect(nl.searchPeople(1), '1 persoon');
    expect(en.searchPeople(1), '1 person');
    expect(en.searchPeople(5), '5 people');
  });

  test('rayon et sujet dans les phrases', () {
    expect(fr.nearbyWidened('5 km'), "Recherche élargie jusqu'à 5 km.");
    expect(nl.nearbyNoneWithin('20 km'), 'Geen notities binnen 20 km.');
    expect(en.feedEmptyTopicTitle('concert'), 'No notes about #concert');
  });

  for (final (locale, t) in [(const Locale('nl'), nl), (const Locale('en'), en)]) {
    testWidgets('« Autour » en ${locale.languageCode}', (tester) async {
      usePhoneSize(tester);
      final provider = MessagesProvider(loader: (_) async => (messages: <Message>[], radius: 20000));
      await tester.pumpWidget(wrap(const FeedScreen(), messages: provider, locale: locale));
      await tester.pumpAndSettle();

      expect(find.text(t.feedTitle), findsOneWidget);
      expect(find.text(t.feedSortNearest), findsOneWidget);
      expect(find.text(t.nearbyBeFirst), findsOneWidget);
      expect(find.text(t.nearbyNoneWithin('20 km')), findsOneWidget);
      expect(find.text('Autour de moi'), findsNothing);

      await tester.tap(find.byTooltip(t.searchOpen));
      await tester.pumpAndSettle();
      expect(find.byTooltip(t.searchClose), findsWidgets);
      expect(find.text(t.searchHintTopic), findsOneWidget);
    });

    testWidgets('« Cette note a disparu » en ${locale.languageCode}', (tester) async {
      usePhoneSize(tester);
      await tester.pumpWidget(wrap(
        Builder(
          builder: (context) => Scaffold(
            body: TextButton(onPressed: () => showNoteGoneDialog(context), child: const Text('ouvrir')),
          ),
        ),
        locale: locale,
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      expect(find.text(t.noteGoneTitle), findsOneWidget);
      await tester.tap(find.text(t.noteGoneSeeMap));
      await tester.pumpAndSettle();
      expect(find.text(t.noteGoneTitle), findsNothing);
    });
  }
}
