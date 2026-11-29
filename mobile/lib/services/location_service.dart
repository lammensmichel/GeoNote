import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationService {
  static Future<LatLng?> getCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) return null;
    }

    if (permission == LocationPermission.deniedForever) return null;

    final position = await Geolocator.getCurrentPosition(
      desiredAccuracy: LocationAccuracy.high,
    );

    final location = LatLng(position.latitude, position.longitude);
    _lastKnown = location;
    return location;
  }

  static LatLng? _lastKnown;

  /// Derniere position obtenue, sinon la position par defaut.
  static LatLng get lastKnownOrDefault => _lastKnown ?? defaultLocation;

  /// Position par defaut quand la localisation est refusee : Bruxelles
  /// (Grand-Place), GeoNote est lance en Belgique.
  static const LatLng defaultLocation = LatLng(50.8467, 4.3525);
}
