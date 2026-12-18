import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/services/api_service.dart';
import 'package:http/http.dart' as http;

void main() {
  test("le code d'erreur de l'API est garde", () {
    final e = apiExceptionFrom(http.Response(
      '{"error":{"code":"WRONG_PASSWORD","message":"Mot de passe incorrect"}}',
      401,
    ));
    expect(e.statusCode, 401);
    expect(e.code, 'WRONG_PASSWORD');
    expect(e.message, 'Mot de passe incorrect');
  });

  test("une reponse qui n'est pas du JSON donne une erreur sans code", () {
    final e = apiExceptionFrom(http.Response('<html>Bad gateway</html>', 502));
    expect(e.statusCode, 502);
    expect(e.code, isNull);
  });
}
