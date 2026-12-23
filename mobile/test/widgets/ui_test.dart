import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/widgets/ui.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  final now = DateTime(2026, 11, 30, 12);
  final fr = lookupAppLocalizations(const Locale('fr'));
  final nl = lookupAppLocalizations(const Locale('nl'));
  final en = lookupAppLocalizations(const Locale('en'));

  // Dans l'appli, flutter_localizations charge les noms de mois au demarrage.
  setUpAll(() => initializeDateFormatting());

  Message note({
    String type = 'standard',
    double? distance,
    DateTime? createdAt,
    DateTime? expiresAt,
    DateTime? scheduledAt,
  }) =>
      Message(
        id: 'm1',
        userId: 'u1',
        username: 'alice',
        content: 'Bonjour',
        latitude: 50.85,
        longitude: 4.35,
        distanceMeters: distance,
        createdAt: createdAt ?? now.subtract(const Duration(minutes: 12)),
        messageType: type,
        expiresAt: expiresAt,
        scheduledAt: scheduledAt,
      );

  test('timeAgo en français', () {
    expect(timeAgo(fr, now, now: now), "à l'instant");
    expect(timeAgo(fr, now.subtract(const Duration(minutes: 12)), now: now), 'il y a 12 min');
    expect(timeAgo(fr, now.subtract(const Duration(hours: 2)), now: now), 'il y a 2 h');
    expect(timeAgo(fr, now.subtract(const Duration(days: 3)), now: now), 'il y a 3 j');
    expect(timeAgo(fr, DateTime(2026, 11, 2), now: now), 'le 2 nov.');
  });

  test('timeAgo en néerlandais et en anglais', () {
    expect(timeAgo(nl, now, now: now), 'zojuist');
    expect(timeAgo(nl, now.subtract(const Duration(minutes: 12)), now: now), '12 min geleden');
    expect(timeAgo(nl, now.subtract(const Duration(hours: 2)), now: now), '2 u geleden');
    expect(timeAgo(nl, DateTime(2026, 11, 2), now: now), 'op 2 nov.');
    expect(timeAgo(en, now, now: now), 'just now');
    expect(timeAgo(en, now.subtract(const Duration(days: 3)), now: now), '3d ago');
    expect(timeAgo(en, DateTime(2026, 11, 2), now: now), 'on Nov 2');
  });

  test('distanceLabel', () {
    expect(distanceLabel(fr, 80), 'à 80 m');
    expect(distanceLabel(fr, 1234), 'à 1,2 km');
    expect(distanceLabel(nl, 1234), 'op 1,2 km');
    expect(distanceLabel(en, 1234), '1.2 km away');
  });

  test('monthYear', () {
    expect(monthYear(fr, DateTime(2026, 11, 3)), 'novembre 2026');
    expect(monthYear(fr, DateTime(2026, 2, 1)), 'février 2026');
    expect(monthYear(nl, DateTime(2026, 11, 3)), 'november 2026');
    expect(monthYear(en, DateTime(2026, 11, 3)), 'November 2026');
  });

  test('shortDuration', () {
    expect(shortDuration(fr, const Duration(days: 3, hours: 4)), '3j 4h');
    expect(shortDuration(nl, const Duration(days: 3, hours: 4)), '3d 4u');
    expect(shortDuration(en, const Duration(days: 3, hours: 4)), '3d 4h');
    expect(shortDuration(fr, const Duration(hours: 2, minutes: 5)), '2h 5min');
    expect(shortDuration(en, const Duration(minutes: 12)), '12min');
  });

  test('capsuleCountdown', () {
    final pending = note(type: 'capsule', scheduledAt: now.add(const Duration(days: 3, hours: 4)));
    expect(capsuleCountdown(fr, pending, now: now), '3j 4h');
    expect(capsuleCountdown(nl, pending, now: now), '3d 4u');
    final past = note(type: 'capsule', scheduledAt: now.subtract(const Duration(minutes: 1)));
    expect(capsuleCountdown(fr, past, now: now), 'ouverte');
    expect(capsuleCountdown(en, note(), now: now), '');
  });

  test('messageMeta dans les 3 langues', () {
    final standard = note(distance: 80, expiresAt: now.add(const Duration(hours: 5, minutes: 20)));
    expect(messageMeta(fr, standard, now: now), 'à 80 m · il y a 12 min · expire dans 5h');
    expect(messageMeta(nl, standard, now: now), 'op 80 m · 12 min geleden · verdwijnt over 5u');
    expect(messageMeta(en, standard, now: now), '80 m away · 12 min ago · expires in 5h');

    final soon = note(expiresAt: now.add(const Duration(minutes: 7)));
    expect(messageMeta(en, soon, now: now), '12 min ago · expires in 7min');
    final expired = note(expiresAt: now.subtract(const Duration(minutes: 1)));
    expect(messageMeta(fr, expired, now: now), 'il y a 12 min');

    expect(messageMeta(fr, note(type: 'mystery'), now: now), 'il y a 12 min · mystère');
    expect(messageMeta(nl, note(type: 'mystery'), now: now), '12 min geleden · mysterie');

    final capsule = note(type: 'capsule', scheduledAt: now.add(const Duration(hours: 2, minutes: 5)));
    expect(messageMeta(fr, capsule, now: now), 'il y a 12 min · capsule, ouverture dans 2h 5min');
    expect(messageMeta(en, capsule, now: now), '12 min ago · capsule, opens in 2h 5min');
    final opened = note(type: 'capsule', scheduledAt: now.subtract(const Duration(hours: 1)));
    expect(messageMeta(en, opened, now: now), '12 min ago · capsule');
  });

  test('messagePreview en néerlandais et en anglais', () {
    final locked = Message(
      id: 'm2',
      userId: 'u1',
      username: 'alice',
      content: '???',
      latitude: 50.85,
      longitude: 4.35,
      createdAt: now,
      messageType: 'mystery',
    );
    expect(messagePreview(nl, locked), 'Mysterienotitie: kom dichterbij om ze te lezen');
    expect(messagePreview(en, locked), 'Mystery note: get closer to read it');
    final capsule = note(type: 'capsule', scheduledAt: now.add(const Duration(days: 2, hours: 1, minutes: 30)));
    expect(messagePreview(en, capsule, now: now), 'Time capsule, opens in 2d 1h');
    expect(messagePreview(fr, capsule, now: now.add(const Duration(days: 3))), 'Bonjour');
  });
}
