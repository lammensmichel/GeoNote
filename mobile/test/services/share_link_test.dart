import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/models/message.dart';
import 'package:geonote/services/share_link.dart';

const _id = '3f2a8c1e-5b7d-4e9a-8c6f-1a2b3c4d5e6f';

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
      final text = shareTextFor(_note(), base: 'https://app.exemple.be');
      expect(text, contains('Super concert ici'));
      expect(text, contains('https://app.exemple.be/n/$_id'));
    });

    test('mystere : jamais son texte, meme deja ouvert', () {
      for (final content in ['???', 'Le tresor est sous le banc']) {
        final text = shareTextFor(_note(type: 'mystery', content: content), base: 'https://app.exemple.be');
        expect(text, isNot(contains(content)));
        expect(text, contains('https://app.exemple.be/n/$_id'));
      }
    });

    test('capsule pas encore ouverte : pas de texte', () {
      final m = _note(type: 'capsule', content: 'Secret', scheduledAt: DateTime.now().add(const Duration(days: 1)));
      final text = shareTextFor(m, base: 'https://app.exemple.be');
      expect(text, isNot(contains('Secret')));
      expect(text, contains('/n/$_id'));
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
