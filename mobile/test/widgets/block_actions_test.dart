import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/widgets/block_actions.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('liste des personnes bloquées : « Débloquer » retire la ligne', (tester) async {
    usePhoneSize(tester);
    final unblocked = <String>[];
    await tester.pumpWidget(wrap(Scaffold(
      body: BlockedUsersSheet(
        loader: () async => [
          {'id': 'u1', 'username': 'bob'},
          {'id': 'u2', 'username': 'carol'},
        ],
        unblock: (id) async => unblocked.add(id),
      ),
    )));
    await tester.pumpAndSettle();

    expect(find.text('Personnes bloquées'), findsOneWidget);
    expect(find.text('bob'), findsOneWidget);
    expect(find.text('carol'), findsOneWidget);

    await tester.tap(find.text('Débloquer').first);
    await tester.pumpAndSettle();

    expect(unblocked, ['u1']);
    expect(find.text('bob'), findsNothing);
    expect(find.text('carol'), findsOneWidget);
  });

  testWidgets('liste vide : message clair, pas de chargement infini', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(body: BlockedUsersSheet(loader: () async => []))));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Vous n’avez bloqué personne.'), findsOneWidget);
  });

  testWidgets('erreur de chargement : « Réessayer » recharge', (tester) async {
    usePhoneSize(tester);
    var calls = 0;
    await tester.pumpWidget(wrap(Scaffold(
      body: BlockedUsersSheet(loader: () async {
        calls++;
        if (calls == 1) throw Exception('réseau');
        return [
          {'id': 'u1', 'username': 'bob'},
        ];
      }),
    )));
    await tester.pumpAndSettle();
    expect(find.text('La liste n’a pas pu être chargée.'), findsOneWidget);

    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('bob'), findsOneWidget);
  });

  testWidgets('bloquer : rien sans confirmation, appel après « Bloquer »', (tester) async {
    usePhoneSize(tester);
    final blocked = <String>[];
    bool? result;
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(
        builder: (context) => TextButton(
          onPressed: () async {
            result = await blockUserWithConfirm(context, 'u9', 'dave', block: (id) async => blocked.add(id));
          },
          child: const Text('ouvrir'),
        ),
      ),
    )));

    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    expect(find.text('Bloquer dave ?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(blocked, isEmpty);
    expect(result, isFalse);

    await tester.tap(find.text('ouvrir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bloquer'));
    await tester.pumpAndSettle();
    expect(blocked, ['u9']);
    expect(result, isTrue);
  });
}
