import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'location_consent.dart';

class LocationService {
  /// Appels au systeme, remplacables dans les tests.
  static Future<bool> Function() serviceEnabled = Geolocator.isLocationServiceEnabled;
  static Future<LocationPermission> Function() checkPermission = Geolocator.checkPermission;
  static Future<LocationPermission> Function() requestPermission = Geolocator.requestPermission;
  static Future<LatLng> Function() readPosition = _readPosition;

  /// Position actuelle, ou null (localisation coupee ou refusee).
  /// Le systeme ne pose sa question qu'apres le volet « Votre position »
  /// (#4, [LocationConsent]). [userAction] : la personne vient d'appuyer
  /// sur un bouton qui a besoin de sa position (« Ma position », note
  /// mystere) ; le volet peut alors revenir apres « Pas maintenant ».
  ///
  /// [timeout] compte seulement l'attente du systeme (sa question et la
  /// mesure), pas le temps de lire le volet : au-dela, TimeoutException.
  static Future<LatLng?> getCurrentLocation({
    bool userAction = false,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    if (!await serviceEnabled().timeout(timeout)) return null;

    final permission = await checkPermission().timeout(timeout);
    if (permission == LocationPermission.denied &&
        !await LocationConsent.mayAskSystem(userAction: userAction)) {
      return null;
    }
    return _askAndRead(permission).timeout(timeout);
  }

  static Future<LatLng?> _askAndRead(LocationPermission permission) async {
    if (permission == LocationPermission.denied) {
      permission = await requestPermission();
      if (permission == LocationPermission.denied) return null;
    }
    if (permission == LocationPermission.deniedForever) return null;

    final location = await readPosition();
    _lastKnown = location;
    return location;
  }

  static Future<LatLng> _readPosition() async {
    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );
    return LatLng(position.latitude, position.longitude);
  }

  static LatLng? _lastKnown;

  /// Position actuelle, sans jamais bloquer (hors volet « Votre position ») :
  /// apres [timeout], ou si la
  /// localisation est refusee ou en erreur, renvoie la derniere position
  /// connue ou la position par defaut.
  static Future<LatLng> currentOrDefault({
    Duration timeout = const Duration(seconds: 8),
  }) async {
    try {
      return await getCurrentLocation(timeout: timeout) ?? lastKnownOrDefault;
    } catch (_) {
      return lastKnownOrDefault;
    }
  }

  /// Derniere position obtenue, sinon la position par defaut.
  static LatLng get lastKnownOrDefault => _lastKnown ?? defaultLocation;

  /// Position par defaut quand la localisation est refusee : Bruxelles
  /// (Grand-Place), GeoNote est lance en Belgique.
  static const LatLng defaultLocation = LatLng(50.8467, 4.3525);
}
