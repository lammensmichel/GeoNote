import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/screens/activity_screen.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('titre en français, plus de « Leaderboard »', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(ActivityScreen(loader: () async => [])));
    await tester.pumpAndSettle();

    expect(find.text('Activité'), findsOneWidget);
    expect(find.text('Les plus actifs près de chez vous'), findsOneWidget);
    expect(find.text('Leaderboard'), findsNothing);
  });

  testWidgets('sans données : état vide, pas de chargement infini', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(ActivityScreen(loader: () async => [])));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text("Pas encore d'activité près de chez vous"), findsOneWidget);
  });

  testWidgets('erreur : message et « Réessayer » qui recharge', (tester) async {
    usePhoneSize(tester);
    var calls = 0;
    await tester.pumpWidget(wrap(ActivityScreen(loader: () async {
      calls++;
      if (calls == 1) throw Exception('réseau');
      return [
        {'username': 'alice', 'total_posts': 3, 'total_likes': 2, 'score': 40},
      ];
    })));
    await tester.pumpAndSettle();

    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);

    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('alice'), findsOneWidget);
    expect(find.text('40 pts'), findsOneWidget);
  });

  testWidgets('requête sans réponse : erreur après le délai', (tester) async {
    usePhoneSize(tester);
    final never = Completer<List<Map<String, dynamic>>>();
    await tester.pumpWidget(wrap(ActivityScreen(
      loader: () => never.future,
      timeout: const Duration(seconds: 2),
    )));
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Réessayer'), findsOneWidget);
  });

  testWidgets('en néerlandais et en anglais : textes et ligne traduits', (tester) async {
    usePhoneSize(tester);
    Future<List<Map<String, dynamic>>> one() async => [
          {'username': 'alice', 'total_posts': 1, 'total_likes': 2, 'score': 20},
        ];

    await tester.pumpWidget(wrap(ActivityScreen(loader: one), locale: const Locale('nl')));
    await tester.pumpAndSettle();
    expect(find.text('Activiteit'), findsOneWidget);
    expect(find.text('De actiefste mensen in je buurt'), findsOneWidget);
    expect(find.text('1 notitie · 2 likes'), findsOneWidget);
    expect(find.text('20 ptn'), findsOneWidget);

    await tester.pumpWidget(wrap(ActivityScreen(loader: one), locale: const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('Most active near you'), findsOneWidget);
    expect(find.text('1 note · 2 likes'), findsOneWidget);
    expect(find.text('20 pts'), findsOneWidget);
  });

  testWidgets('en français : nombre de notes et de j\'aime', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(ActivityScreen(loader: () async => [
          {'username': 'bob', 'total_posts': 3, 'total_likes': 1, 'score': 35},
        ])));
    await tester.pumpAndSettle();
    expect(find.text("3 notes · 1 j'aime"), findsOneWidget);
    expect(find.text('Actualiser'), findsNothing);
  });
}
