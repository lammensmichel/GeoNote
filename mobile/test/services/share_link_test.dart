import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/services/share_link.dart';

const _id = '3f2a8c1e-5b7d-4e9a-8c6f-1a2b3c4d5e6f';
final _fr = lookupAppLocalizations(const Locale('fr'));

Message _note({String type = 'standard', String visibility = 'public', String content = 'Super concert ici #live', DateTime? scheduledAt}) =>
    Message(
      id: _id,
      userId: 'u1',
      username: 'alice',
      content: content,
      latitude: 50.8467,
      longitude: 4.3525,
      visibility: visibility,
      messageType: type,
      scheduledAt: scheduledAt,
      createdAt: DateTime(2026, 12, 10),
    );

void main() {
  group('noteLink', () {
    test('ajoute /n/<id> a l\'adresse de l\'appli', () {
      expect(noteLink(_id, base: 'https://app.exemple.be'), 'https://app.exemple.be/n/$_id');
      expect(noteLink(_id, base: 'https://app.exemple.be/'), 'https://app.exemple.be/n/$_id');
    });

    test('adresse par defaut : l\'appli web actuelle', () {
      expect(noteLink(_id), startsWith('https://'));
      expect(noteLink(_id), endsWith('/n/$_id'));
    });
  });

  group('sharedNoteIdFrom', () {
    test('lit l\'identifiant d\'un lien /n/<id>', () {
      expect(sharedNoteIdFrom(Uri.parse('https://app.exemple.be/n/$_id')), _id);
      expect(sharedNoteIdFrom(Uri.parse('https://app.exemple.be/n/$_id/')), _id);
      expect(sharedNoteIdFrom(Uri.parse('https://app.exemple.be/n/${_id.toUpperCase()}')), _id);
      expect(sharedNoteIdFrom(Uri.parse('https://app.exemple.be/n/$_id?utm=x')), _id);
    });

    test('ignore toute autre adresse', () {
      for (final url in [
        'https://app.exemple.be/',
        'https://app.exemple.be/n/',
        'https://app.exemple.be/n/pas-un-uuid',
        'https://app.exemple.be/x/$_id',
        'https://app.exemple.be/n/$_id/plus',
        'https://app.exemple.be/n/..%2F..%2Fme',
      ]) {
        expect(sharedNoteIdFrom(Uri.parse(url)), isNull, reason: url);
      }
    });
  });

  group('canShare', () {
    test('seulement les notes publiques', () {
      expect(canShare(_note()), isTrue);
      expect(canShare(_note(visibility: 'private')), isFalse);
      expect(canShare(_note(visibility: 'friends')), isFalse);
      final pending = _note(type: 'capsule', scheduledAt: DateTime.now().add(const Duration(days: 1)));
      expect(canShare(pending), isFalse);
    });
  });

  group('shareTextFor', () {
    test('note standard : texte et lien', () {
      final text = shareTextFor(_note(), _fr, base: 'https://app.exemple.be');
      expect(text, contains('Super concert ici'));
      expect(text, contains('https://app.exemple.be/n/$_id'));
    });

    test('mystere : jamais son texte, meme deja ouvert', () {
      for (final content in ['???', 'Le tresor est sous le banc']) {
        final text = shareTextFor(_note(type: 'mystery', content: content), _fr, base: 'https://app.exemple.be');
        expect(text, isNot(contains(content)));
        expect(text, contains('https://app.exemple.be/n/$_id'));
      }
    });

    test('capsule pas encore ouverte : pas de texte', () {
      final m = _note(type: 'capsule', content: 'Secret', scheduledAt: DateTime.now().add(const Duration(days: 1)));
      final text = shareTextFor(m, _fr, base: 'https://app.exemple.be');
      expect(text, isNot(contains('Secret')));
      expect(text, contains('/n/$_id'));
    });
  });

  group('shareTextFor dans les 3 langues', () {
    const base = 'https://app.exemple.be';
    final nl = lookupAppLocalizations(const Locale('nl'));
    final en = lookupAppLocalizations(const Locale('en'));

    test('texte exact en français', () {
      expect(shareTextFor(_note(), _fr, base: base),
          'Super concert ici #live\n\nDécouvrez cette note sur GeoNote : $base/n/$_id');
    });

    test('néerlandais et anglais : lien gardé, mystère jamais envoyé', () {
      for (final t in [nl, en]) {
        expect(shareTextFor(_note(), t, base: base), startsWith('Super concert ici #live\n\n'));
        expect(shareTextFor(_note(), t, base: base), endsWith('$base/n/$_id'));
        final mystery = shareTextFor(_note(type: 'mystery', content: 'Sous le banc'), t, base: base);
        expect(mystery, isNot(contains('Sous le banc')));
        expect(mystery, endsWith('\n$base/n/$_id'));
      }
      expect(shareTextFor(_note(), en, base: base), contains('Discover this note on GeoNote'));
      expect(shareTextFor(_note(), nl, base: base), contains('Ontdek deze notitie op GeoNote'));
    });

    test('un texte avec accolades ou apostrophes est envoyé tel quel', () {
      const content = "C'est {vraiment} beau ici";
      expect(shareTextFor(_note(content: content), en, base: base), startsWith('$content\n\n'));
    });
  });

  group('note d\'un lien en attente', () {
    test('rendue une seule fois', () {
      setPendingSharedNote(_id);
      expect(hasPendingSharedNote, isTrue);
      expect(takePendingSharedNote(), _id);
      expect(hasPendingSharedNote, isFalse);
      expect(takePendingSharedNote(), isNull);
    });
  });
}
