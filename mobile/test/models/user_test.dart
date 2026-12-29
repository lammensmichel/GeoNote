import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/models/user.dart';

void main() {
  group('User.fromJson', () {
    test('parse un user complet', () {
      final json = {
        'id': 'abc-123',
        'username': 'alice_explore',
        'email': 'alice@test.com',
        'avatar_url': null,
        'is_anonymous': false,
        'created_at': '2026-03-01T10:00:00Z',
      };

      final user = User.fromJson(json);

      expect(user.id, 'abc-123');
      expect(user.username, 'alice_explore');
      expect(user.email, 'alice@test.com');
      expect(user.isAnonymous, false);
      // Ancienne API sans auth_provider : compte a mot de passe.
      expect(user.authProvider, 'email');
      expect(user.hasPassword, isTrue);
    });

    test('compte Google : pas de mot de passe', () {
      final user = User.fromJson({
        'id': 'g1',
        'username': 'gina',
        'auth_provider': 'google.com',
        'created_at': '2026-11-30T10:00:00Z',
      });
      expect(user.authProvider, 'google.com');
      expect(user.hasPassword, isFalse);
      expect(User.fromJson(user.toJson()).authProvider, 'google.com');
    });

    test('toJson roundtrip', () {
      final user = User(
        id: 'abc',
        username: 'bob',
        email: 'bob@test.com',
        createdAt: DateTime.utc(2026, 3, 1),
      );

      final json = user.toJson();
      final restored = User.fromJson(json);

      expect(restored.id, user.id);
      expect(restored.username, user.username);
    });

    test('règles acceptées (#88)', () {
      final old = User.fromJson({'id': 'r1', 'username': 'rita', 'created_at': '2026-12-29T10:00:00Z'});
      expect(old.rulesAccepted, isFalse, reason: 'ancienne API : règles à montrer');

      final user = User.fromJson({
        'id': 'r1',
        'username': 'rita',
        'auth_provider': 'google.com',
        'rules_accepted': true,
        'created_at': '2026-12-29T10:00:00Z',
      });
      expect(user.rulesAccepted, isTrue);
      expect(User.fromJson(user.toJson()).rulesAccepted, isTrue);

      final changed = user.copyWith(rulesAccepted: false);
      expect(changed.rulesAccepted, isFalse);
      expect(changed.authProvider, 'google.com');
      expect(changed.id, 'r1');
    });
  });
}
