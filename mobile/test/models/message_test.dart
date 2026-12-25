import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/models/message.dart';

void main() {
  group('Message.fromJson', () {
    test('parse un message complet', () {
      final json = {
        'id': 'abc-123',
        'user_id': 'user-1',
        'username': 'alice',
        'content': 'Hello world',
        'latitude': 48.8566,
        'longitude': 2.3522,
        'visibility': 'public',
        'hashtags': ['paris', 'test'],
        'likes_count': 5,
        'comments_count': 2,
        'distance_meters': 150.5,
        'created_at': '2026-03-07T10:00:00Z',
      };

      final message = Message.fromJson(json);

      expect(message.id, 'abc-123');
      expect(message.username, 'alice');
      expect(message.latitude, 48.8566);
      expect(message.hashtags, ['paris', 'test']);
      expect(message.likesCount, 5);
      expect(message.distanceMeters, 150.5);
    });

    test('gere les champs optionnels absents', () {
      final json = {
        'id': 'abc-123',
        'user_id': 'user-1',
        'username': 'bob',
        'content': 'Minimal',
        'latitude': 0.0,
        'longitude': 0.0,
        'created_at': '2026-03-07T10:00:00Z',
      };

      final message = Message.fromJson(json);

      expect(message.visibility, 'public');
      expect(message.hashtags, isEmpty);
      expect(message.likesCount, 0);
      expect(message.distanceMeters, isNull);
      expect(message.teaser, '');
      expect(message.authorOfficial, isFalse);
    });

    test('lit l\'accroche et le compte officiel', () {
      final message = Message.fromJson({
        'id': 'abc-123',
        'user_id': 'user-1',
        'username': 'GeoNote',
        'content': '???',
        'latitude': 50.85,
        'longitude': 4.35,
        'created_at': '2026-12-04T10:00:00Z',
        'message_type': 'mystery',
        'teaser': 'Sous le pont, un secret',
        'author_official': true,
      });

      expect(message.teaser, 'Sous le pont, un secret');
      expect(message.authorOfficial, isTrue);
      expect(message.isLocked, isTrue);
    });

    test('lit les champs des notes sponsorisees', () {
      final m = Message.fromJson({
        'id': 'abc-123',
        'user_id': 'user-1',
        'username': 'shop',
        'content': 'Promo',
        'latitude': 50.85,
        'longitude': 4.35,
        'created_at': '2026-12-25T10:00:00Z',
        'is_sponsored': true,
        'advertiser_name': 'Chez Paul',
        'campaign_id': 'camp-1',
      });
      expect(m.isSponsored, isTrue);
      expect(m.advertiserName, 'Chez Paul');
      expect(m.campaignId, 'camp-1');

      final plain = Message.fromJson({
        'id': 'x',
        'user_id': 'u',
        'username': 'bob',
        'content': 'Salut',
        'latitude': 0.0,
        'longitude': 0.0,
        'created_at': '2026-12-25T10:00:00Z',
        'is_sponsored': false,
      });
      expect(plain.isSponsored, isFalse);
      expect(plain.advertiserName, '');
      expect(plain.campaignId, '');
    });
  });
}
