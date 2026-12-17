import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/widgets/message_card.dart';
import 'package:geonote/widgets/note_gone_dialog.dart';

import 'test_helpers.dart';

Message _withVisibility(String visibility) => Message(
      id: 'n1',
      userId: 'u1',
      username: 'alice',
      content: 'Bonjour',
      latitude: 50.8467,
      longitude: 4.3525,
      visibility: visibility,
      createdAt: DateTime(2026, 12, 10),
    );

void main() {
  testWidgets('« Partager » est proposé pour une note publique', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: _withVisibility('public'), onReport: () {}))));
    await tester.tap(find.byTooltip("Plus d'options"));
    await tester.pumpAndSettle();
    expect(find.text('Partager'), findsOneWidget);
    expect(find.text('Signaler'), findsOneWidget);
  });

  testWidgets('pas de « Partager » pour une note privée', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(
      body: MessageCard(message: _withVisibility('private'), showDelete: true, onDelete: () {}),
    )));
    await tester.tap(find.byTooltip("Plus d'options"));
    await tester.pumpAndSettle();
    expect(find.text('Partager'), findsNothing);
    expect(find.text('Supprimer'), findsOneWidget);
  });

  testWidgets('menu caché quand il ne propose rien', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: _withVisibility('private')))));
    expect(find.byTooltip("Plus d'options"), findsNothing);
  });

  testWidgets('« Cette note a disparu » ramène à la carte', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Builder(
      builder: (context) => Scaffold(
        body: TextButton(onPressed: () => showNoteGoneDialog(context), child: const Text('ouvrir')),
      ),
    )));
    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Cette note a disparu'), findsOneWidget);
    await tester.tap(find.text('Voir la carte'));
    await tester.pumpAndSettle();
    expect(find.text('Cette note a disparu'), findsNothing);
  });
}
