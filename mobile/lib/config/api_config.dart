class ApiConfig {
  // Adresse de l'API, choisie au build :
  //   flutter build web --dart-define=API_URL=https://geo-note-pi.vercel.app/api/v1
  // Sans API_URL : API locale (docker compose).
  // Android emulateur : http://10.0.2.2:3001/api/v1
  // Device physique : IP de la machine.
  static const String baseUrl = String.fromEnvironment(
    'API_URL',
    defaultValue: 'http://localhost:3001/api/v1',
  );
}
