import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Langues de l'appli, dans l'ordre du volet « Langue ».
const appLanguageCodes = ['fr', 'nl', 'en'];

/// Nom de chaque langue dans sa propre langue (jamais traduit).
const appLanguageNames = {
  'fr': 'Français',
  'nl': 'Nederlands',
  'en': 'English',
};

/// Langue a utiliser pour les langues preferees [preferred] (celle choisie
/// dans l'appli, sinon celles du telephone, par ordre de preference) : la
/// premiere que l'appli connait, sinon l'anglais.
Locale resolveAppLocale(List<Locale>? preferred) {
  for (final locale in preferred ?? const <Locale>[]) {
    if (appLanguageCodes.contains(locale.languageCode)) {
      return Locale(locale.languageCode);
    }
  }
  return const Locale('en');
}

/// Langue choisie dans Moi → Réglages → Langue, gardee sur l'appareil
/// (pas sur le compte : elle reste apres une deconnexion).
/// `null` = suivre la langue du telephone.
class LocaleProvider extends ChangeNotifier {
  static const prefsKey = 'app_locale';

  Locale? _locale;

  Locale? get locale => _locale;

  Future<void> init() async {
    String? code;
    try {
      final prefs = await SharedPreferences.getInstance();
      code = prefs.getString(prefsKey);
    } catch (_) {
      // Stockage indisponible (ex. navigateur qui le bloque) : langue du telephone.
    }
    final saved = appLanguageCodes.contains(code) ? Locale(code!) : null;
    if (saved != _locale) {
      _locale = saved;
      notifyListeners();
    }
  }

  /// [code] : 'fr', 'nl' ou 'en' ; `null` pour suivre le telephone.
  Future<void> setLanguage(String? code) async {
    if (code != null && !appLanguageCodes.contains(code)) return;
    final next = code == null ? null : Locale(code);
    if (next == _locale) return;
    _locale = next;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      if (code == null) {
        await prefs.remove(prefsKey);
      } else {
        await prefs.setString(prefsKey, code);
      }
    } catch (_) {
      // Pas de stockage : le choix vaut jusqu'a la fermeture de l'appli.
    }
  }
}
