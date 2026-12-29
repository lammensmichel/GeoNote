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
  /// [prompt] faux : jamais de volet (par exemple sous la fiche d'une note
  /// partagee) ; seulement la position deja autorisee.
  ///
  /// [timeout] borne les verifications et la mesure (TimeoutException
  /// au-dela). Le temps de lire le volet ne compte pas ; la question du
  /// systeme a son propre delai, plus long ([permissionTimeout]).
  static Future<LatLng?> getCurrentLocation({
    bool userAction = false,
    bool prompt = true,
    Duration timeout = const Duration(seconds: 10),
  }) async {
    final permission = await _check().timeout(timeout);
    if (permission == null || permission == LocationPermission.deniedForever) return null;
    if (permission == LocationPermission.denied) {
      if (!prompt) return null;
      if (!await LocationConsent.mayAskSystem(userAction: userAction)) return null;
      final answer = await _request();
      if (answer == LocationPermission.denied || answer == LocationPermission.deniedForever) {
        // Refus dans la question du systeme : on ne redemande plus au
        // chargement, seulement apres une action de la personne.
        await LocationConsent.systemRefused();
        return null;
      }
    }
    final location = await readPosition().timeout(timeout);
    _lastKnown = location;
    return location;
  }

  /// Delai de la question du systeme : la personne la lit, mais une bulle
  /// de navigateur ignoree ne doit pas bloquer la carte sans fin.
  static Duration permissionTimeout = const Duration(seconds: 60);

  /// Permission actuelle, ou null si la localisation est coupee.
  static Future<LocationPermission?> _check() async {
    if (!await serviceEnabled()) return null;
    return checkPermission();
  }

  /// Une seule question du systeme a la fois (Android refuse la deuxieme).
  /// Le delai est dans la question partagee : apres une bulle ignoree, la
  /// question suivante repart de zero au lieu d'attendre l'ancienne.
  static Future<LocationPermission>? _requesting;
  static Future<LocationPermission> _request() => _requesting ??=
      requestPermission().timeout(permissionTimeout).whenComplete(() => _requesting = null);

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
