import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/widgets/block_actions.dart';
import 'package:geonote/widgets/message_card.dart';

import 'test_helpers.dart';

/// Carte d'une note, fiche d'une note et blocage traduits (ticket #3).
void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final nl = lookupAppLocalizations(const Locale('nl'));
  final en = lookupAppLocalizations(const Locale('en'));

  Message friendsNote() => Message(
        id: 'n1',
        userId: 'u1',
        username: 'alice',
        content: 'Bonjour',
        latitude: 50.8467,
        longitude: 4.3525,
        visibility: 'friends',
        createdAt: DateTime(2026, 12, 10),
      );

  test('ouvertures d\'un mystère : singulier et pluriel', () {
    expect(fr.noteOpenings(0), '0 ouverture');
    expect(fr.noteOpenings(1), '1 ouverture');
    expect(fr.noteOpenings(3), '3 ouvertures');
    expect(en.noteOpenings(1), '1 unlock');
    expect(en.noteOpenings(2), '2 unlocks');
    expect(nl.noteOpenings(2), '2 keer geopend');
  });

  test('textes avec paramètres', () {
    expect(fr.noteCounter("J'aime", 3), "J'aime : 3");
    expect(en.noteCounter('Likes', 3), 'Likes: 3');
    expect(fr.noteMysteryHowTo(50), 'Approchez-vous à moins de 50 m pour la lire.');
    expect(en.blockTitle('dave'), 'Block dave?');
    expect(nl.noteBlockUser('dave'), 'dave blokkeren');
    expect(fr.noteCommentsCount(2), 'Commentaires (2)');
  });

  testWidgets('menu « … » de la carte en anglais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(
      Scaffold(body: MessageCard(message: friendsNote(), onReport: () {}, onBlock: () {})),
      locale: const Locale('en'),
    ));
    expect(find.byTooltip('Visible to your friends'), findsOneWidget);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Report'), findsOneWidget);
    expect(find.text('Block alice'), findsOneWidget);
    // Note des amis : pas de partage.
    expect(find.text('Share'), findsNothing);
  });

  testWidgets('menu « … » de la carte en néerlandais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(
      Scaffold(body: MessageCard(message: friendsNote(), showDelete: true, onDelete: () {})),
      locale: const Locale('nl'),
    ));
    await tester.tap(find.byTooltip('Meer opties'));
    await tester.pumpAndSettle();
    expect(find.text('Verwijderen'), findsOneWidget);
  });

  testWidgets('confirmation de blocage en anglais', (tester) async {
    usePhoneSize(tester);
    final blocked = <String>[];
    await tester.pumpWidget(wrap(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => blockUserWithConfirm(context, 'u9', 'dave', block: (id) async => blocked.add(id)),
            child: const Text('open'),
          ),
        ),
      ),
      locale: const Locale('en'),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.text('Block dave?'), findsOneWidget);
    expect(find.textContaining('Me → Settings → Blocked people'), findsOneWidget);
    await tester.tap(find.text('Block'));
    await tester.pumpAndSettle();
    expect(blocked, ['u9']);
    expect(find.text('dave is blocked'), findsOneWidget);
  });

  testWidgets('liste des personnes bloquées vide en néerlandais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(
      Scaffold(body: BlockedUsersSheet(loader: () async => [])),
      locale: const Locale('nl'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Geblokkeerde personen'), findsOneWidget);
    expect(find.text('Je hebt niemand geblokkeerd.'), findsOneWidget);
  });

  test('le chemin vers les personnes bloquées reprend les noms des menus', () {
    for (final t in [fr, nl, en]) {
      expect(t.blockMessage, contains('${t.navMe} → ${t.settingsTitle} → ${t.settingsBlocked}'), reason: t.localeName);
    }
  });
}
