import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../models/message.dart';
import '../services/api_service.dart';

/// Notes trouvees et rayon vraiment utilise par le serveur (en metres).
typedef NearbyResult = ({List<Message> messages, int radius});

/// Charge les notes autour d'un point (remplacable dans les tests).
typedef NearbyLoader = Future<NearbyResult> Function(LatLng center);

/// Rayon demande. Le serveur l'elargit (5 km, puis 20 km) s'il trouve moins
/// de 5 notes.
const int kNearbyRadius = 1000;

Future<NearbyResult> _defaultLoader(LatLng center) => ApiService().getNearbyMessages(
      latitude: center.latitude,
      longitude: center.longitude,
      radius: kNearbyRadius,
      widen: true,
    );

/// Une liste de notes autour d'un centre. La carte et « Autour » ont chacune
/// la leur : bouger la carte ne change pas « Autour de moi ».
class NearbyNotes extends ChangeNotifier {
  NearbyNotes(this._loader);

  final NearbyLoader _loader;
  List<Message> _messages = [];
  int _radius = kNearbyRadius;
  LatLng? _center;
  bool _loading = false;
  bool _loaded = false;
  String? _error;

  /// Numero du dernier chargement : une reponse en retard est ignoree.
  int _request = 0;

  List<Message> get messages => _messages;

  /// Rayon vraiment utilise, en metres.
  int get radius => _radius;

  /// Centre du dernier chargement demande.
  LatLng? get center => _center;
  bool get loading => _loading;

  /// Vrai apres une premiere reponse du serveur.
  bool get loaded => _loaded;
  String? get error => _error;

  /// Peu ou pas de notes ici : le serveur a cherche plus loin.
  bool get isSparse => _loaded && (_radius > kNearbyRadius || _messages.isEmpty);

  /// Aucune note a moins de [kNearbyRadius] du centre.
  bool get nobodyHere => !_messages.any((m) => (m.distanceMeters ?? double.infinity) <= kNearbyRadius);

  Future<void> load(LatLng center) async {
    final request = ++_request;
    _center = center;
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      final result = await _loader(center);
      if (request != _request) return;
      _messages = result.messages;
      _radius = result.radius;
      _loaded = true;
    } catch (e) {
      if (request != _request) return;
      _error = e.toString();
    }

    _loading = false;
    notifyListeners();
  }

  /// Recharge autour du meme centre (rien si la liste n'a jamais ete chargee).
  Future<void> reload() async {
    final center = _center;
    if (center != null) await load(center);
  }

  void _clear() {
    _request++;
    _messages = [];
    _radius = kNearbyRadius;
    _center = null;
    _loading = false;
    _loaded = false;
    _error = null;
  }

  @override
  void dispose() {
    _request++;
    super.dispose();
  }
}

class MessagesProvider extends ChangeNotifier {
  MessagesProvider({NearbyLoader? loader})
      : map = NearbyNotes(loader ?? _defaultLoader),
        around = NearbyNotes(loader ?? _defaultLoader) {
    map.addListener(notifyListeners);
    around.addListener(notifyListeners);
  }

  final ApiService _api = ApiService();

  /// Notes de la carte, autour du centre de la carte.
  final NearbyNotes map;

  /// Notes de l'onglet « Autour », autour de l'utilisateur.
  final NearbyNotes around;

  /// Oublie les deux listes (nouvelle session : les notes privees du compte
  /// precedent ne doivent pas rester). Ne previent personne : a appeler avant
  /// de construire les ecrans.
  void clear() {
    map._clear();
    around._clear();
  }

  Future<void> create({
    required String content,
    required double latitude,
    required double longitude,
    String visibility = 'public',
    String messageType = 'standard',
    String? scheduledAt,
  }) async {
    await _api.createMessage(
      content: content,
      latitude: latitude,
      longitude: longitude,
      visibility: visibility,
      messageType: messageType,
      scheduledAt: scheduledAt,
    );
  }

  Future<void> toggleLike(String messageId) async {
    await _api.toggleLike(messageId);
  }

  Future<Map<String, dynamic>> toggleLikeAndReturn(String messageId) async {
    return await _api.toggleLikeRaw(messageId);
  }

  @override
  void dispose() {
    map.dispose();
    around.dispose();
    super.dispose();
  }
}
