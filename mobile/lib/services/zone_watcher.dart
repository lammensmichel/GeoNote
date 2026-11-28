import 'dart:async';

import 'package:latlong2/latlong.dart';

/// Surveille les changements autour de l'utilisateur, sans WebSocket.
///
/// Toutes les [interval], demande au serveur la « version » de la zone
/// (`GET /zone/version`). Elle change seulement quand un message public
/// apparait ou disparait a proximite : on ne recharge la carte qu'a ce moment.
/// Marche sur Vercel (pas de connexion longue) et evite que toute la Belgique
/// recharge a chaque nouveau message.
class ZoneWatcher {
  ZoneWatcher({
    required this.fetchVersion,
    required this.onChanged,
    this.interval = const Duration(seconds: 15),
  });

  /// Renvoie la version de la zone, ou null en cas d'erreur (on reessaie au
  /// tour suivant).
  final Future<int?> Function(LatLng center) fetchVersion;

  /// Appele quand la zone a change depuis le dernier tour.
  final void Function() onChanged;

  final Duration interval;

  Timer? _timer;
  LatLng? _center;
  int? _lastVersion;
  bool _polling = false;

  bool get isRunning => _timer != null;

  /// Change la zone surveillee. Meme centre : on garde la reference (sinon un
  /// message poste juste apres un rechargement passerait inapercu). Nouveau
  /// centre : on lit tout de suite la version de reference, avant que
  /// l'appelant ne recharge la carte.
  void setCenter(LatLng center) {
    if (center == _center) return;
    _center = center;
    _lastVersion = null;
    if (isRunning) poll();
  }

  void start() {
    if (_timer != null) return;
    _timer = Timer.periodic(interval, (_) => poll());
    poll();
  }

  /// Arrete les verifications (appli en arriere-plan, ecran ferme).
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  /// Un tour de verification. Public pour les tests.
  Future<void> poll() async {
    final center = _center;
    if (center == null || _polling) return;
    _polling = true;
    try {
      final version = await fetchVersion(center);
      // Le centre a change pendant la requete : la reponse ne vaut plus rien.
      if (version == null || !identical(center, _center)) return;
      final previous = _lastVersion;
      _lastVersion = version;
      if (previous != null && previous != version) onChanged();
    } finally {
      _polling = false;
    }
  }
}
