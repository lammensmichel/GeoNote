import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/providers/messages_provider.dart';
import 'package:latlong2/latlong.dart';

import '../widgets/test_helpers.dart';

void main() {
  const brussels = LatLng(50.8467, 4.3525);
  const liege = LatLng(50.6326, 5.5797);

  test('la carte et « Autour » gardent chacune leur liste et leur centre', () async {
    final provider = MessagesProvider(
      loader: (c) async => (
        messages: [note(c == brussels ? 'bruxelles' : 'liege')],
        radius: c == brussels ? 1000 : 5000,
      ),
    );
    await provider.around.load(brussels);
    await provider.map.load(liege);

    expect(provider.around.messages.single.id, 'bruxelles');
    expect(provider.around.center, brussels);
    expect(provider.around.radius, 1000);
    expect(provider.map.messages.single.id, 'liege');
    expect(provider.map.center, liege);
    expect(provider.map.radius, 5000);
  });

  test('une réponse en retard ne remplace pas la plus récente', () async {
    final slow = Completer<NearbyResult>();
    final notes = NearbyNotes(
      (c) => c == brussels ? slow.future : Future.value((messages: [note('liege')], radius: 1000)),
    );
    final first = notes.load(brussels);
    await notes.load(liege);
    slow.complete((messages: [note('bruxelles')], radius: 1000));
    await first;

    expect(notes.messages.single.id, 'liege');
    expect(notes.loading, isFalse);
  });

  test('zone peu remplie : rayon élargi ou liste vide', () async {
    var result = (messages: [note('a', distance: 200)], radius: 1000);
    final notes = NearbyNotes((_) async => result);
    expect(notes.isSparse, isFalse, reason: 'rien de chargé');

    await notes.load(brussels);
    expect(notes.isSparse, isFalse);

    result = (messages: [note('a', distance: 200)], radius: 5000);
    await notes.reload();
    expect(notes.isSparse, isTrue);
    expect(notes.nobodyHere, isFalse);

    result = (messages: [note('a', distance: 3000)], radius: 5000);
    await notes.reload();
    expect(notes.nobodyHere, isTrue);

    result = (messages: [], radius: 20000);
    await notes.reload();
    expect(notes.isSparse, isTrue);
    expect(notes.nobodyHere, isTrue);
  });

  test('clear oublie les listes, même avec une requête en cours', () async {
    final pending = Completer<NearbyResult>();
    final provider = MessagesProvider(loader: (_) => pending.future);
    final load = provider.around.load(brussels);
    provider.clear();
    pending.complete((messages: [note('privee')], radius: 1000));
    await load;

    expect(provider.around.messages, isEmpty);
    expect(provider.around.loaded, isFalse);
    expect(provider.around.center, isNull);
  });

  test('erreur : les notes déjà affichées restent', () async {
    var fail = false;
    final notes = NearbyNotes((_) async {
      if (fail) throw Exception('réseau');
      return (messages: [note('a')], radius: 1000);
    });
    await notes.load(brussels);
    fail = true;
    await notes.reload();
    expect(notes.error, isNotNull);
    expect(notes.messages, hasLength(1));
    expect(notes.loading, isFalse);
  });
}
