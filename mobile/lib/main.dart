import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'config/theme.dart';
import 'providers/auth_provider.dart';
import 'providers/events_provider.dart';
import 'providers/messages_provider.dart';
import 'screens/home_screen.dart';
import 'screens/welcome_screen.dart';
import 'widgets/ui.dart';

void main() {
  runApp(const GeoNoteApp());
}

class GeoNoteApp extends StatelessWidget {
  const GeoNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => MessagesProvider()),
        ChangeNotifierProvider(create: (_) => EventsProvider()),
      ],
      child: MaterialApp(
        title: 'GeoNote',
        debugShowCheckedModeBanner: false,
        theme: GeoNoteTheme.light,
        // Le theme sombre existe encore (GeoNoteTheme.dark) mais l'appli
        // reste en clair pour l'instant.
        themeMode: ThemeMode.light,
        home: const _AuthGate(),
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
    await context.read<AuthProvider>().init();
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
