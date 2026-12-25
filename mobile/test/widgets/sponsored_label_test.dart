import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/widgets/message_card.dart';
import 'package:geonote/widgets/ui.dart';

import 'test_helpers.dart';

Message _note({bool sponsored = false, String advertiser = ''}) => Message(
      id: 'm1',
      userId: 'u1',
      username: 'boulangerie',
      content: 'Croissant offert ce matin',
      latitude: 50.85,
      longitude: 4.35,
      createdAt: DateTime.now(),
      isSponsored: sponsored,
      advertiserName: advertiser,
      campaignId: sponsored ? 'c1' : '',
    );

void main() {
  testWidgets('une note sponsorisee porte « Sponsorisé · commerce » dans le fil', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: _note(sponsored: true, advertiser: 'Chez Paul')))));
    expect(find.byType(SponsoredLabel), findsOneWidget);
    expect(find.text('Sponsorisé · Chez Paul'), findsOneWidget);
  });

  testWidgets("une note ordinaire n'a pas d'etiquette", (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: _note()))));
    expect(find.byType(SponsoredLabel), findsNothing);
    expect(find.textContaining('Sponsorisé'), findsNothing);
  });

  testWidgets('etiquette en neerlandais et en anglais', (tester) async {
    usePhoneSize(tester);
    final m = _note(sponsored: true, advertiser: 'Chez Paul');
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: m)), locale: const Locale('nl')));
    expect(find.text('Gesponsord · Chez Paul'), findsOneWidget);
    await tester.pumpWidget(wrap(Scaffold(body: MessageCard(message: m)), locale: const Locale('en')));
    await tester.pumpAndSettle();
    expect(find.text('Sponsored · Chez Paul'), findsOneWidget);
  });

  testWidgets('un nom de commerce tres long ne deborde pas', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(Scaffold(
      body: MessageCard(message: _note(sponsored: true, advertiser: 'Très longue enseigne ' * 10)),
    )));
    expect(tester.takeException(), isNull);
    expect(find.byType(SponsoredLabel), findsOneWidget);
  });

  test('sans nom de commerce : « Sponsorisé » seul', () {
    final fr = lookupAppLocalizations(const Locale('fr'));
    expect(sponsoredText(fr, _note(sponsored: true)), 'Sponsorisé');
    expect(sponsoredText(fr, _note(sponsored: true, advertiser: '  ')), 'Sponsorisé');
    expect(sponsoredText(fr, _note(sponsored: true, advertiser: 'Chez Paul')), 'Sponsorisé · Chez Paul');
  });
}
