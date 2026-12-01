import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../widgets/auth_buttons.dart';
import '../widgets/ui.dart';
import 'legal_screen.dart';

/// Ecran d'accueil (maquette « 1. Bienvenue »).
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // Halo orange pale en haut, comme la maquette.
          Positioned(
            top: -120,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 510,
                height: 470,
                decoration: const BoxDecoration(
                  color: GeoNoteTheme.accentSoft,
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.elliptical(255, 235),
                  ),
                ),
              ),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: GeoNoteTheme.maxContentWidth),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 40, 24, 24),
                        child: SizedBox(
                          height: (constraints.maxHeight - 64).clamp(560.0, 900.0),
                          child: const _WelcomeContent(),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WelcomeContent extends StatelessWidget {
  const _WelcomeContent();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const BrandLogo(),
              const SizedBox(height: 20),
              Semantics(
                header: true,
                child: const Text(
                  'GeoNote',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 34,
                    height: 40 / 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: GeoNoteTheme.text,
                  ),
                ),
              ),
              const SizedBox(height: 20),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 290),
                child: const Text(
                  'Laissez un mot là où vous êtes. Découvrez ceux des autres autour de vous.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    height: 24 / 17,
                    color: GeoNoteTheme.textSecondary,
                  ),
                ),
              ),
            ],
          ),
        ),
        const AuthButtons(),
        const SizedBox(height: 6),
        Center(
          child: TextButton(
            onPressed: () => context.read<AuthProvider>().continueAsGuest(),
            style: TextButton.styleFrom(
              foregroundColor: GeoNoteTheme.textSecondary,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            child: const Text(
              "Regarder d'abord, sans compte",
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
            ),
          ),
        ),
        const SizedBox(height: 2),
        TextButton(
          onPressed: () => openLegal(context),
          style: TextButton.styleFrom(
            foregroundColor: GeoNoteTheme.textTertiary,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          ),
          child: const Text(
            'En continuant, vous acceptez les conditions et la politique de confidentialité.',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, height: 17 / 12, decoration: TextDecoration.underline),
          ),
        ),
      ],
    );
  }
}
