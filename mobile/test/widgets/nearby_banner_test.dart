import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/providers/messages_provider.dart';
import 'package:geonote/screens/feed_screen.dart';
import 'package:geonote/widgets/nearby_banner.dart';
import 'package:latlong2/latlong.dart';

import 'test_helpers.dart';

Future<NearbyNotes> _loaded(List<Message> messages, int radius) async {
  final notes = NearbyNotes((_) async => (messages: messages, radius: radius));
  await notes.load(const LatLng(50.8467, 4.3525));
  return notes;
}

void main() {
  test('zoom : plus c\'est loin, plus on dézoome', () {
    expect(zoomForDistance(5000, 50.85, 150), closeTo(11.5, 0.2));
    expect(zoomForDistance(20000, 50.85, 150), closeTo(9.5, 0.2));
    expect(zoomForDistance(1, 50.85, 150), 15);
  });

  testWidgets('bandeau : notes plus loin, boutons actifs', (tester) async {
    usePhoneSize(tester);
    final notes = await _loaded([note('a', distance: 3000)], 5000);
    var written = 0;
    var shown = 0;
    await tester.pumpWidget(wrap(Scaffold(
      body: NearbyBanner(notes: notes, onWrite: () => written++, onShowAll: () => shown++),
    )));

    expect(find.text('Soyez le premier à laisser une note ici'), findsOneWidget);
    expect(find.text("Recherche élargie jusqu'à 5 km."), findsOneWidget);
    await tester.tap(find.text('Écrire une note'));
    await tester.tap(find.text('Voir les notes'));
    expect((written, shown), (1, 1));
  });

  testWidgets('bandeau : rien à 20 km, pas de « Voir les notes »', (tester) async {
    usePhoneSize(tester);
    final notes = await _loaded([], 20000);
    await tester.pumpWidget(wrap(Scaffold(
      body: NearbyBanner(notes: notes, onWrite: () {}, onShowAll: () {}),
    )));

    expect(find.text('Aucune note à moins de 20 km.'), findsOneWidget);
    expect(find.text('Voir les notes'), findsNothing);
  });

  testWidgets('« Autour » charge à l\'ouverture de l\'onglet et annonce le rayon', (tester) async {
    usePhoneSize(tester);
    var calls = 0;
    final provider = MessagesProvider(loader: (_) async {
      calls++;
      return (messages: [note('a', distance: 400)], radius: 5000);
    });
    await tester.pumpWidget(wrap(const FeedScreen(active: false), messages: provider));
    await tester.pump(const Duration(seconds: 10));
    expect(calls, 0);

    await tester.pumpWidget(wrap(const FeedScreen(), messages: provider));
    await tester.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Peu de notes par ici'), findsOneWidget);
    expect(find.text("Recherche élargie jusqu'à 5 km."), findsOneWidget);
    expect(find.text('texte a'), findsOneWidget);
  });

  testWidgets('« Autour » vide : invite à écrire', (tester) async {
    usePhoneSize(tester);
    final provider = MessagesProvider(loader: (_) async => (messages: <Message>[], radius: 20000));
    await tester.pumpWidget(wrap(const FeedScreen(), messages: provider));
    await tester.pumpAndSettle();

    expect(find.text('Soyez le premier à laisser une note ici'), findsOneWidget);
    expect(find.text('Aucune note à moins de 20 km.'), findsOneWidget);
    expect(find.text('Écrire une note'), findsOneWidget);
  });
}
