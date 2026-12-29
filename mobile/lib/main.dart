import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/theme.dart';
import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'providers/auth_provider.dart';
import 'providers/events_provider.dart';
import 'providers/locale_provider.dart';
import 'providers/messages_provider.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'services/location_consent.dart';
import 'services/share_link.dart';
import 'widgets/document_language.dart';
import 'widgets/location_consent_sheet.dart';
import 'widgets/ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Web : Firebase est pret avant le premier clic. Sinon le clic sur
  // « Continuer avec Google » charge d'abord le SDK, et Firefox (1 s de
  // tolerance apres un clic, contre 5 s pour Chrome) bloque la fenetre Google.
  if (kIsWeb) {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.web);
    } catch (_) {
      // La connexion Google reessaiera au clic ; le reste de l'appli marche.
    }
  }
  // Lien partage `/n/<id>` (#66) : la carte ouvrira cette note.
  if (kIsWeb) setPendingSharedNote(sharedNoteIdFrom(Uri.base));
  // Langue choisie lue avant le premier ecran : pas de changement de langue
  // visible au demarrage (#3).
  final language = LocaleProvider();
  await language.init();
  // Volet « Votre position » avant la question du systeme (#4).
  LocationConsent.prompt = _showLocationConsent;
  runApp(GeoNoteApp(language: language));
}

/// Navigateur de l'appli : le volet « Votre position » s'ouvre au-dessus de
/// l'ecran affiche, quel qu'il soit.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

Future<bool?> _showLocationConsent() async {
  final context = appNavigatorKey.currentState?.overlay?.context;
  if (context == null || !context.mounted) return null;
  return showLocationConsentSheet(context);
}

class GeoNoteApp extends StatelessWidget {
  final LocaleProvider? language;

  const GeoNoteApp({super.key, this.language});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => MessagesProvider()),
        ChangeNotifierProvider(create: (_) => EventsProvider()),
        ChangeNotifierProvider(create: (_) => language ?? (LocaleProvider()..init())),
      ],
      child: Consumer<LocaleProvider>(
        builder: (context, language, _) => MaterialApp(
          title: 'GeoNote',
          navigatorKey: appNavigatorKey,
          debugShowCheckedModeBanner: false,
          theme: GeoNoteTheme.light,
          // Le theme sombre existe encore (GeoNoteTheme.dark) mais l'appli
          // reste en clair pour l'instant.
          themeMode: ThemeMode.light,
          // Langue choisie dans les Reglages, sinon celle du telephone (#3).
          locale: language.locale,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          localeListResolutionCallback: (preferred, _) => resolveAppLocale(preferred),
          // `<html lang>` de l'appli web suit la langue affichee (#3).
          builder: (context, child) =>
              DocumentLanguage(child: child ?? const SizedBox.shrink()),
          home: const _AuthGate(),
        ),
      ),
    );
  }
}

/// Bienvenue tant qu'on n'est ni connecte ni invite, sinon l'appli.
class _AuthGate extends StatefulWidget {
  const _AuthGate();

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final auth = context.read<AuthProvider>();
    await auth.init();
    // Une note partagee s'ouvre sans compte : on entre en invite.
    if (hasPendingSharedNote && !auth.isLoggedIn && !auth.isGuest) auth.continueAsGuest();
    if (mounted) setState(() => _ready = true);
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Scaffold(
        backgroundColor: Colors.white,
        body: Center(child: BrandLogo()),
      );
    }

    final auth = context.watch<AuthProvider>();
    final inApp = auth.isLoggedIn || auth.isGuest;

    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      child: KeyedSubtree(
        key: ValueKey<bool>(inApp),
        child: inApp ? const HomeScreen() : const WelcomeScreen(),
      ),
    );
  }
}
