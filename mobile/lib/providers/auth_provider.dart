import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../services/api_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiService _api = ApiService();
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

  /// Supprime le compte sur le serveur, puis deconnecte. Leve ApiException
  /// (mot de passe incorrect, reseau) sans deconnecter.
  Future<void> deleteAccount(String password) async {
    await _api.deleteAccount(password);
    await logout();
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
