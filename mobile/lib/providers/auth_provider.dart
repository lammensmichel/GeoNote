import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../services/api_service.dart';
import '../services/external_sign_in.dart';

class AuthProvider extends ChangeNotifier {
  AuthProvider({ExternalSignIn? externalSignIn})
      : _external = externalSignIn ?? FirebaseExternalSignIn();

  final ApiService _api = ApiService();
  final ExternalSignIn _external;
  User? _user;
  String? _token;
  bool _loading = false;
  bool _guest = false;

  User? get user => _user;
  bool get isLoggedIn => _token != null;
  bool get loading => _loading;

  /// Mode invite : l'utilisateur regarde la carte et le fil sans compte.
  bool get isGuest => _guest && !isLoggedIn;

  /// « Regarder d'abord, sans compte » (ecran Bienvenue).
  void continueAsGuest() {
    _guest = true;
    notifyListeners();
  }

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString('token');
    if (_token != null) {
      _api.setToken(_token);
      try {
        _user = await _api.getMe();
      } catch (_) {
        // Token expired or invalid — clear session
        _token = null;
        _api.setToken(null);
        await prefs.remove('token');
      }
    }
    notifyListeners();
  }

  Future<void> register({
    required String username,
    required String email,
    required String password,
    required bool acceptTerms,
    required bool ageConfirmed,
  }) async {
    _loading = true;
    notifyListeners();

    try {
      final result = await _api.register(
        username: username,
        email: email,
        password: password,
        acceptTerms: acceptTerms,
        ageConfirmed: ageConfirmed,
      );
      await _saveAuth(result.token, result.user);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    _loading = true;
    notifyListeners();

    try {
      final result = await _api.login(email: email, password: password);
      await _saveAuth(result.token, result.user);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Ouvre la connexion Google et renvoie le jeton Firebase obtenu. Leve
  /// ExternalSignInCancelled (fenetre fermee) ou ExternalSignInException.
  Future<String> googleIdToken() => _external.googleIdToken();

  /// Ouvre la session GeoNote avec un jeton Firebase (voir [googleIdToken]).
  /// Leve ApiException ; code `CONSENT_REQUIRED` si un compte doit etre cree
  /// et que les deux consentements manquent, `USERNAME_TAKEN` si le pseudo
  /// choisi est deja pris.
  Future<void> loginWithFirebase(
    String idToken, {
    bool acceptTerms = false,
    bool ageConfirmed = false,
    String? username,
  }) async {
    _loading = true;
    notifyListeners();

    try {
      final result = await _api.firebaseLogin(
        idToken: idToken,
        acceptTerms: acceptTerms,
        ageConfirmed: ageConfirmed,
        username: username,
      );
      await _saveAuth(result.token, result.user);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  /// Supprime le compte sur le serveur, puis deconnecte. Leve ApiException
  /// (mot de passe incorrect, reseau) sans deconnecter.
  Future<void> deleteAccount(String password) async {
    await _api.deleteAccount(password: password);
    await logout();
  }

  /// Compte Google : refait la connexion Google (connexion recente exigee
  /// par l'API), puis supprime le compte et deconnecte. Leve
  /// ExternalSignInCancelled, ExternalSignInException ou ApiException.
  Future<void> deleteAccountWithGoogle() async {
    final idToken = await _external.googleIdToken();
    await _api.deleteAccount(idToken: idToken);
    await logout();
  }

  /// Vrai si la version en cours des « Règles de GeoNote » est acceptée.
  bool get rulesAccepted => _user?.rulesAccepted ?? false;

  /// Enregistre l'acceptation des règles ([version] = celle montrée).
  Future<void> acceptRules(String version) async {
    await _api.acceptRules(version);
    if (_user != null) _user = _user!.copyWith(rulesAccepted: true);
    notifyListeners();
  }

  /// Le serveur a répondu RULES_NOT_ACCEPTED (règles changées depuis la
  /// connexion) : elles seront montrées au prochain essai.
  void markRulesNotAccepted() {
    if (_user == null || !_user!.rulesAccepted) return;
    _user = _user!.copyWith(rulesAccepted: false);
    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('token');
    _token = null;
    _user = null;
    _guest = false;
    _api.setToken(null);
    notifyListeners();
  }

  Future<void> _saveAuth(String token, User user) async {
    _token = token;
    _user = user;
    _api.setToken(token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('token', token);
  }
}
