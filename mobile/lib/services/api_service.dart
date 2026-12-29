import 'dart:convert';
import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import '../models/message.dart';
import '../models/user.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  String? _token;

  String? get token => _token;

  void setToken(String? token) => _token = token;

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  // ---- Auth ----

  Future<({String token, User user})> register({
    required String username,
    required String email,
    required String password,
    required bool acceptTerms,
    required bool ageConfirmed,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/register'),
      headers: _headers,
      body: jsonEncode({
        'username': username,
        'email': email,
        'password': password,
        'accept_terms': acceptTerms,
        'age_confirmed': ageConfirmed,
      }),
    );
    return _parseAuthResponse(response);
  }

  /// Supprime definitivement le compte et toutes ses donnees (RGPD).
  /// Confirmation par le mot de passe, ou par un jeton Firebase tout juste
  /// obtenu (compte Google, sans mot de passe).
  Future<void> deleteAccount({String? password, String? idToken}) async {
    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/me'),
      headers: _headers,
      body: jsonEncode({
        if (password != null) 'password': password,
        if (idToken != null) 'id_token': idToken,
      }),
    );
    _checkError(response);
  }

  Future<({String token, User user})> login({
    required String email,
    required String password,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/login'),
      headers: _headers,
      body: jsonEncode({'email': email, 'password': password}),
    );
    return _parseAuthResponse(response);
  }

  /// Connexion avec un jeton Firebase (Google). Le consentement et le
  /// pseudo ne sont exiges que si le compte n'existe pas encore : l'API
  /// repond alors `CONSENT_REQUIRED`, puis `USERNAME_REQUIRED` ou
  /// `USERNAME_TAKEN` ([ApiException.code]).
  Future<({String token, User user})> firebaseLogin({
    required String idToken,
    bool acceptTerms = false,
    bool ageConfirmed = false,
    String? username,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/auth/firebase'),
      headers: _headers,
      body: jsonEncode({
        'id_token': idToken,
        'accept_terms': acceptTerms,
        'age_confirmed': ageConfirmed,
        if (username != null) 'username': username,
      }),
    );
    return _parseAuthResponse(response);
  }

  ({String token, User user}) _parseAuthResponse(http.Response response) {
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    if (response.statusCode >= 400) {
      throw ApiException(
        body['error']?['message'] ?? 'Erreur',
        statusCode: response.statusCode,
        code: body['error']?['code'] as String?,
      );
    }
    final data = body['data'] as Map<String, dynamic>;
    return (
      token: data['token'] as String,
      user: User.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<User> getMe() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/auth/me'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return User.fromJson(body['data'] as Map<String, dynamic>);
  }

  /// Enregistre l'acceptation des « Règles de GeoNote » ([version] = celle
  /// montrée ; une autre que celle du serveur donne 409 RULES_OUTDATED).
  Future<void> acceptRules(String version) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/me/rules'),
      headers: _headers,
      body: jsonEncode({'version': version}),
    );
    _checkError(response);
  }

  // ---- Messages ----

  /// Notes autour d'un point. Avec [widen], le serveur cherche plus loin (5 km,
  /// puis 20 km) s'il trouve moins de 5 notes ; `radius` est le rayon utilise.
  Future<({List<Message> messages, int radius})> getNearbyMessages({
    required double latitude,
    required double longitude,
    int radius = 1000,
    int limit = 50,
    String sort = 'distance',
    String? hashtag,
    bool widen = false,
  }) async {
    final params = {
      'lat': latitude.toString(),
      'lng': longitude.toString(),
      'radius': radius.toString(),
      'limit': limit.toString(),
      'sort': sort,
      if (hashtag != null && hashtag.isNotEmpty) 'hashtag': hashtag,
      if (widen) 'widen': 'true',
    };
    final uri = Uri.parse('${ApiConfig.baseUrl}/messages/nearby')
        .replace(queryParameters: params);
    final response = await http.get(uri, headers: _headers);
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final data = body['data'] as Map<String, dynamic>;
    final list = data['messages'] as List<dynamic>;
    return (
      messages: list.map((e) => Message.fromJson(e as Map<String, dynamic>)).toList(),
      radius: (data['radius'] as num?)?.toInt() ?? radius,
    );
  }

  Future<Message> createMessage({
    required String content,
    required double latitude,
    required double longitude,
    String visibility = 'public',
    String messageType = 'standard',
    int mysteryRadius = 50,
    String? scheduledAt,
  }) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/messages'),
      headers: _headers,
      body: jsonEncode({
        'content': content,
        'latitude': latitude,
        'longitude': longitude,
        'visibility': visibility,
        'message_type': messageType,
        if (messageType == 'mystery') 'mystery_radius': mysteryRadius,
        if (scheduledAt != null) 'scheduled_at': scheduledAt,
      }),
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return Message.fromJson(body['data'] as Map<String, dynamic>);
  }

  Future<void> deleteMessage(String id) async {
    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/messages/$id'),
      headers: _headers,
    );
    _checkError(response);
  }

  Future<List<Message>> getUserMessages(String userId) async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/messages'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['messages'] as List<dynamic>;
    return list.map((e) => Message.fromJson(e as Map<String, dynamic>)).toList();
  }

  /// Une note ouverte depuis un lien partage (`/n/<id>`). null quand elle
  /// n'existe plus ou n'est pas visible : l'API repond 404 dans tous ces
  /// cas, sans dire pourquoi.
  Future<Message?> getMessage(String id) async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/messages/${Uri.encodeComponent(id)}'),
      headers: _headers,
    );
    if (response.statusCode == 404) return null;
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return Message.fromJson(body['data']['message'] as Map<String, dynamic>);
  }

  // ---- Mystery unlock ----

  Future<Map<String, dynamic>> unlockMystery(String messageId, double lat, double lng) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/messages/$messageId/unlock'),
      headers: _headers,
      body: jsonEncode({'latitude': lat, 'longitude': lng}),
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>;
  }

  // ---- Heatmap ----

  /// Version de la zone autour de (lat, lng) : change quand un message public
  /// y apparait ou disparait. Renvoie null en cas d'erreur.
  Future<int?> getZoneVersion(double lat, double lng, {int radius = 1000}) async {
    try {
      final uri = Uri.parse('${ApiConfig.baseUrl}/zone/version').replace(queryParameters: {
        'lat': lat.toString(),
        'lng': lng.toString(),
        'radius': radius.toString(),
      });
      final response = await http.get(uri, headers: _headers).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      return (body['data']['version'] as num).toInt();
    } catch (_) {
      return null;
    }
  }

  Future<List<Map<String, dynamic>>> getHeatmap(double lat, double lng, {int radius = 1000}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/heatmap').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
    });
    final response = await http.get(uri, headers: _headers);
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['points'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  // ---- Leaderboard ----

  Future<List<Map<String, dynamic>>> getLeaderboard(double lat, double lng, {int radius = 5000}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/leaderboard').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
    });
    final response = await http.get(uri, headers: _headers);
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['leaderboard'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  // ---- Gamification profile ----

  Future<Map<String, dynamic>> getMyProfile() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/me/profile'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getUserProfile(String userId) async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/profile'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>;
  }

  // ---- Events ----

  Future<List<Map<String, dynamic>>> getEvents(double lat, double lng, {int radius = 5000}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/events').replace(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'radius': radius.toString(),
    });
    final response = await http.get(uri, headers: _headers);
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['events'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  // ---- Search ----

  Future<Map<String, dynamic>> search(String query, {String type = 'hashtag', int limit = 20, int offset = 0}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/search').replace(queryParameters: {
      'q': query,
      'type': type,
      'limit': limit.toString(),
      'offset': offset.toString(),
    });
    final response = await http.get(uri, headers: _headers);
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getPopularHashtags({int limit = 10}) async {
    final uri = Uri.parse('${ApiConfig.baseUrl}/search/hashtags/popular').replace(queryParameters: {
      'limit': limit.toString(),
    });
    final response = await http.get(uri, headers: _headers);
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['hashtags'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  // ---- Interactions ----

  Future<Map<String, dynamic>> toggleReaction(String messageId, String emoji) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/messages/$messageId/react'),
      headers: _headers,
      body: jsonEncode({'emoji': emoji}),
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>;
  }

  Future<bool> toggleLike(String messageId) async {
    final data = await toggleLikeRaw(messageId);
    return data['liked'] as bool;
  }

  Future<Map<String, dynamic>> toggleLikeRaw(String messageId) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/messages/$messageId/like'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    return body['data'] as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getComments(String messageId) async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/messages/$messageId/comments'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['comments'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  Future<void> addComment(String messageId, String content) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/messages/$messageId/comments'),
      headers: _headers,
      body: jsonEncode({'content': content}),
    );
    _checkError(response);
  }

  Future<void> deleteComment(String commentId) async {
    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/comments/$commentId'),
      headers: _headers,
    );
    _checkError(response);
  }

  Future<void> reportMessage(String messageId, String reason, {String description = ''}) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/messages/$messageId/report'),
      headers: _headers,
      body: jsonEncode({
        'reason': reason,
        'description': description,
      }),
    );
    _checkError(response);
  }

  // ---- Blocage (ticket #5) ----

  /// Bloque un utilisateur : ses notes et commentaires disparaissent pour moi,
  /// et les miens pour lui.
  Future<void> blockUser(String userId) async {
    final response = await http.post(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/block'),
      headers: _headers,
    );
    _checkError(response);
  }

  Future<void> unblockUser(String userId) async {
    final response = await http.delete(
      Uri.parse('${ApiConfig.baseUrl}/users/$userId/block'),
      headers: _headers,
    );
    _checkError(response);
  }

  /// Personnes que j'ai bloquées : `id`, `username`, `blocked_at`.
  Future<List<Map<String, dynamic>>> getBlockedUsers() async {
    final response = await http.get(
      Uri.parse('${ApiConfig.baseUrl}/me/blocks'),
      headers: _headers,
    );
    _checkError(response);
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['data']['users'] as List<dynamic>;
    return list.cast<Map<String, dynamic>>();
  }

  void _checkError(http.Response response) {
    if (response.statusCode >= 400) throw apiExceptionFrom(response);
  }
}

/// Erreur de l'API a partir d'une reponse >= 400 : statut HTTP et code
/// (`error.code`, ex. `WRONG_PASSWORD`) pour que l'appli choisisse le texte
/// dans sa langue. Une reponse qui n'est pas du JSON (page d'erreur d'un
/// proxy) donne une erreur sans code.
@visibleForTesting
ApiException apiExceptionFrom(http.Response response) {
  Map<String, dynamic>? error;
  try {
    final body = jsonDecode(response.body);
    if (body is Map<String, dynamic> && body['error'] is Map<String, dynamic>) {
      error = body['error'] as Map<String, dynamic>;
    }
  } on FormatException {
    error = null;
  }
  return ApiException(
    error?['message'] as String? ?? 'Erreur ${response.statusCode}',
    statusCode: response.statusCode,
    code: error?['code'] as String?,
  );
}

class ApiException implements Exception {
  final String message;
  final int statusCode;

  /// Code d'erreur de l'API (ex. `CONSENT_REQUIRED`), si connu.
  final String? code;
  const ApiException(this.message, {this.statusCode = 0, this.code});

  @override
  String toString() => message;
}
