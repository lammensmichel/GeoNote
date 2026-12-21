import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/services/api_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('POST /auth/firebase envoie le pseudo choisi (et seulement alors)', () async {
    final bodies = <Map<String, dynamic>>[];
    final client = MockClient((request) async {
      expect(request.url.path, endsWith('/auth/firebase'));
      bodies.add(jsonDecode(request.body) as Map<String, dynamic>);
      return http.Response(
        jsonEncode({
          'success': true,
          'data': {
            'token': 't',
            'user': {'id': 'u1', 'username': 'promeneur', 'created_at': '2026-12-21T00:00:00Z'},
          },
        }),
        200,
      );
    });

    await http.runWithClient(() async {
      await ApiService().firebaseLogin(idToken: 'tok');
      final r = await ApiService().firebaseLogin(
        idToken: 'tok',
        acceptTerms: true,
        ageConfirmed: true,
        username: 'promeneur',
      );
      expect(r.user.username, 'promeneur');
    }, () => client);

    expect(bodies[0].containsKey('username'), isFalse);
    expect(bodies[1], {
      'id_token': 'tok',
      'accept_terms': true,
      'age_confirmed': true,
      'username': 'promeneur',
    });
  });
}
