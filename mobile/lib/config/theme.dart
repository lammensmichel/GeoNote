import 'package:flutter/material.dart';

/// Couleurs, tailles et theme de GeoNote (maquette « refonte des ecrans »).
///
/// Clair, epure, police systeme : SF sur Apple, Roboto sur Android et le web.
/// Pas de degrade.
class GeoNoteTheme {
  GeoNoteTheme._();

  // ---- Couleurs de la maquette ----

  /// Accent (bouton +, icones, pastilles). Contraste 3,45:1 sur blanc :
  /// reserve aux formes et icones (seuil 3:1), pas au texte courant.
  static const Color accent = Color(0xFFF2542D);

  /// Accent fonce pour le TEXTE orange et les boutons a texte blanc :
  /// 5,2:1 sur blanc, 4,7:1 sur #F2F2F7 (seuil 4,5:1).
  static const Color accentText = Color(0xFFC43D1B);

  /// Fond doux de l'accent (bouton « J'aime », icone des notes).
  static const Color accentSoft = Color(0xFFFFF3EE);

  static const Color text = Color(0xFF1C1C1E);
  static const Color textSecondary = Color(0xFF6B6B70);
  static const Color textTertiary = Color(0xFF75757A);
  static const Color textMuted = Color(0xFF4A4A4F);

  static const Color background = Color(0xFFF2F2F7);
  static const Color surface = Colors.white;
  static const Color separator = Color(0xFFE5E5EA);
  static const Color border = Color(0xFFD9D9DE);
  static const Color handle = Color(0xFFD1D1D6);
  static const Color chevron = Color(0xFFB0B0B5);
  static const Color mapBackground = Color(0xFFEEF0EC);
  static const Color locationBlue = Color(0xFF0A84FF);

  static const Color error = Color(0xFFD70015);
  // Rouge plus clair en mode sombre : lisible sur fond fonce (contraste AA).
  static const Color errorOnDark = Color(0xFFF87171);

  /// Ancien nom, garde pour les ecrans qui l'utilisent encore.
  static const Color primary = accent;

  /// Couleurs d'avatar (initiale blanche lisible : contraste >= 4,5:1).
  static const List<Color> avatarColors = [
    Color(0xFF1F7A45),
    Color(0xFF0A6ED1),
    Color(0xFF8E3CC0),
    Color(0xFFA85400),
    accentText,
  ];

  static Color avatarColorFor(String name) {
    if (name.isEmpty) return avatarColors.first;
    final code = name.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) & 0x7fffffff);
    return avatarColors[code % avatarColors.length];
  }

  // ---- Tailles ----

  static const double radiusCard = 20;
  static const double radiusButton = 14;
  static const double radiusSheet = 26;

  /// Largeur max du contenu hors carte sur grand ecran (web, ordinateur).
  static const double maxContentWidth = 480;

  /// Zone cliquable minimale (accessibilite).
  static const double minTap = 44;

  static const List<BoxShadow> floatingShadow = [
    BoxShadow(color: Color(0x1A000000), blurRadius: 16, offset: Offset(0, 4)),
  ];

  static const List<BoxShadow> cardShadow = [
    BoxShadow(color: Color(0x24000000), blurRadius: 28, offset: Offset(0, 8)),
  ];

  static final ThemeData light = _build(Brightness.light);

  /// Garde pour plus tard : l'appli demarre et reste en clair pour l'instant.
  static final ThemeData dark = _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final scheme = ColorScheme.fromSeed(
      seedColor: accent,
      brightness: brightness,
    ).copyWith(
      primary: isDark ? accent : accentText,
      onPrimary: Colors.white,
      secondary: accent,
      error: isDark ? errorOnDark : error,
      surface: isDark ? const Color(0xFF1C1C1E) : surface,
      onSurface: isDark ? Colors.white : text,
      onSurfaceVariant: isDark ? const Color(0xFFAEAEB2) : textSecondary,
      outline: border,
      outlineVariant: separator,
    );

    final base = ThemeData(
      brightness: brightness,
      colorScheme: scheme,
      useMaterial3: true,
    );

    final textTheme = base.textTheme.apply(
      bodyColor: isDark ? Colors.white : text,
      displayColor: isDark ? Colors.white : text,
    );

    return base.copyWith(
      scaffoldBackgroundColor: isDark ? Colors.black : background,
      textTheme: textTheme,
      dividerColor: separator,
      dividerTheme: const DividerThemeData(color: separator, thickness: 1, space: 1),
      splashFactory: InkSparkle.splashFactory,
      appBarTheme: AppBarTheme(
        backgroundColor: isDark ? Colors.black : background,
        foregroundColor: isDark ? Colors.white : text,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? const Color(0xFF1C1C1E) : surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusCard)),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: isDark ? const Color(0xFF2C2C2E) : surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton)),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: text,
        contentTextStyle: const TextStyle(color: Colors.white, fontSize: 15),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton)),
        width: maxContentWidth - 32,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: accentText,
          foregroundColor: Colors.white,
          minimumSize: const Size(minTap, minTap),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusButton)),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: accentText,
          minimumSize: const Size(minTap, minTap),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500),
        ),
      ),
      checkboxTheme: CheckboxThemeData(
        fillColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? accentText : null,
        ),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(color: accent),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: isDark ? const Color(0xFF1C1C1E) : background,
        hintStyle: const TextStyle(color: textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusButton),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusButton),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusButton),
          borderSide: const BorderSide(color: accentText, width: 1.5),
        ),
      ),
    );
  }
}
