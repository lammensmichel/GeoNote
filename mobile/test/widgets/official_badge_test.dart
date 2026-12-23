import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/widgets/message_card.dart';
import 'package:geonote/widgets/ui.dart';

import 'test_helpers.dart';

Message _note({bool official = false, String type = 'standard', String content = 'Bonjour', String teaser = ''}) =>
    Message(
      id: 'm1',
      userId: 'u1',
      username: official ? 'GeoNote' : 'alice',
      content: content,
      latitude: 50.85,
      longitude: 4.35,
      createdAt: DateTime.now(),
      messageType: type,
      teaser: teaser,
      authorOfficial: official,
    );

void main() {
  testWidgets('badge GeoNote seulement pour le compte officiel', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: _note(official: true)))));
    expect(find.byType(OfficialBadge), findsOneWidget);

    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: _note()))));
    expect(find.byType(OfficialBadge), findsNothing);
  });

  testWidgets("l'accroche remplace le texte d'attente d'un mystere verrouille", (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(
      body: MessageCard(message: _note(official: true, type: 'mystery', content: '???', teaser: 'Sous le pont, un secret')),
    )));
    expect(find.text('Sous le pont, un secret'), findsOneWidget);
    expect(find.text('???'), findsNothing);
  });

  test('messagePreview', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(messagePreview(fr, _note(type: 'mystery', content: '???')), 'Note mystère : approchez-vous pour la lire');
    expect(messagePreview(fr, _note(type: 'mystery', content: '???', teaser: 'Indice')), 'Indice');
    // Une fois ouvert, on montre le vrai texte, pas l'accroche.
    expect(messagePreview(fr, _note(type: 'mystery', content: 'Le secret', teaser: 'Indice')), 'Le secret');
  });
}
