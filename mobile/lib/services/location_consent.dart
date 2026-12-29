import 'package:shared_preferences/shared_preferences.dart';

/// Choix enregistré sur l'appareil après le volet « Votre position » (#4).
enum LocationChoice { unknown, accepted, declined }

/// Consentement avant la première demande de position (#4).
///
/// Le téléphone ou le navigateur ne pose sa propre question qu'après le
/// volet « Votre position » de GeoNote, qui dit à quoi sert la position.
/// - « Autoriser la position » : enregistré, on ne remontre plus le volet.
/// - « Pas maintenant » : enregistré, rien n'est demandé au chargement ; le
///   volet revient seulement quand la personne le demande (« Ma position »,
///   ouvrir une note mystère).
/// - Volet fermé sans choix : rien n'est demandé, seulement jusqu'au
///   prochain lancement.
class LocationConsent {
  static const prefsKey = 'location_consent';

  /// Montre le volet et renvoie le choix (null : fermé sans choisir).
  /// Installé par l'appli (main.dart). Sans volet, on ne demande jamais la
  /// position au système.
  static Future<bool?> Function()? prompt;

  /// Lecture et écriture du choix, remplaçables dans les tests.
  static Future<LocationChoice> Function() load = _loadPrefs;
  static Future<void> Function(LocationChoice) save = _savePrefs;

  static LocationChoice? _choice;
  static bool _dismissed = false;
  static Future<bool>? _asking;

  /// Vrai si l'on peut demander la position au système. [userAction] : la
  /// personne vient d'appuyer sur un bouton qui a besoin de sa position.
  /// Plusieurs appels en même temps ne montrent qu'un seul volet.
  static Future<bool> mayAskSystem({bool userAction = false}) async {
    final choice = _choice ??= await _safeLoad();
    if (choice == LocationChoice.accepted) return true;
    if (!userAction && (choice == LocationChoice.declined || _dismissed)) return false;
    return _asking ??= _ask().whenComplete(() => _asking = null);
  }

  /// Vrai si la personne a choisi « Pas maintenant » (ou refuse dans la
  /// question du systeme) : la carte n'affiche pas « Position indisponible ».
  static bool get declined => _choice == LocationChoice.declined;

  /// Refus dans la question du systeme apres « Autoriser la position » :
  /// enregistre comme « Pas maintenant », pour ne pas redemander au
  /// lancement suivant sans action de la personne.
  static Future<void> systemRefused() async {
    _choice = LocationChoice.declined;
    try {
      await save(LocationChoice.declined);
    } catch (_) {
      // Pas enregistré : valable jusqu'au prochain lancement.
    }
  }

  static Future<bool> _ask() async {
    final show = prompt;
    if (show == null) return false;
    bool? answer;
    try {
      answer = await show();
    } catch (_) {
      answer = null;
    }
    if (answer == null) {
      _dismissed = true;
      return false;
    }
    final choice = answer ? LocationChoice.accepted : LocationChoice.declined;
    _choice = choice;
    try {
      await save(choice);
    } catch (_) {
      // Pas enregistré : le volet reviendra au prochain lancement.
    }
    return answer;
  }

  static Future<LocationChoice> _safeLoad() async {
    try {
      return await load();
    } catch (_) {
      return LocationChoice.unknown;
    }
  }

  static Future<LocationChoice> _loadPrefs() async {
    final prefs = await SharedPreferences.getInstance();
    return switch (prefs.getString(prefsKey)) {
      'accepted' => LocationChoice.accepted,
      'declined' => LocationChoice.declined,
      _ => LocationChoice.unknown,
    };
  }

  static Future<void> _savePrefs(LocationChoice choice) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(prefsKey, choice.name);
  }

  /// Pour les tests : oublie le choix lu et le volet en cours.
  static void resetForTest() {
    _choice = null;
    _dismissed = false;
    _asking = null;
    prompt = null;
    load = _loadPrefs;
    save = _savePrefs;
  }
}
