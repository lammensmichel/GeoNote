class ApiConfig {
  /// Adresse de l'API, choisie a la compilation :
  ///   flutter build web --dart-define=API_BASE_URL=https://<projet>.vercel.app/api/v1
  /// Sans valeur : l'API locale (Docker). Emulateur Android : http://10.0.2.2:3001/api/v1.
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://localhost:3001/api/v1',
  );
}
