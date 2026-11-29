import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../screens/email_auth_screen.dart';
import 'ui.dart';

/// Les boutons de connexion de la maquette « Bienvenue ».
///
/// Apple, Google et Facebook ne sont pas encore branches : ils affichent
/// « Bientôt disponible ». « Continuer avec un e-mail » ouvre la connexion
/// ou l'inscription par e-mail.
class AuthButtons extends StatelessWidget {
  /// Appele juste avant d'ouvrir l'ecran e-mail (ex. fermer un volet).
  final VoidCallback? onBeforeEmail;

  const AuthButtons({super.key, this.onBeforeEmail});

  void _openEmail(BuildContext context) {
    final navigator = Navigator.of(context);
    onBeforeEmail?.call();
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const EmailAuthScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AuthButton(
          label: 'Continuer avec Apple',
          background: Colors.black,
          foreground: Colors.white,
          icon: const Icon(Icons.apple, size: 22, color: Colors.white),
          onPressed: () => showSoon(context),
        ),
        const SizedBox(height: 12),
        _AuthButton(
          label: 'Continuer avec Google',
          background: Colors.white,
          foreground: GeoNoteTheme.text,
          borderColor: GeoNoteTheme.border,
          icon: const _GoogleLogo(size: 20),
          onPressed: () => showSoon(context),
        ),
        const SizedBox(height: 12),
        _AuthButton(
          label: 'Continuer avec Facebook',
          // Bleu Facebook un peu plus fonce (#166FE5, celui de leur propre
          // bouton) : texte blanc a 4,7:1 au lieu de 4,2:1 avec #1877F2.
          background: const Color(0xFF166FE5),
          foreground: Colors.white,
          icon: const Icon(Icons.facebook, size: 22, color: Colors.white),
          onPressed: () => showSoon(context),
        ),
        const SizedBox(height: 12),
        _AuthButton(
          label: 'Continuer avec un e-mail',
          background: GeoNoteTheme.background,
          foreground: GeoNoteTheme.text,
          icon: const Icon(Icons.mail_outline_rounded, size: 22, color: GeoNoteTheme.text),
          onPressed: () => _openEmail(context),
        ),
      ],
    );
  }
}

class _AuthButton extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final Widget icon;
  final VoidCallback onPressed;

  const _AuthButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.icon,
    required this.onPressed,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 54,
      child: TextButton(
        onPressed: onPressed,
        style: TextButton.styleFrom(
          backgroundColor: background,
          foregroundColor: foreground,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(GeoNoteTheme.radiusButton),
            side: borderColor != null ? BorderSide(color: borderColor!) : BorderSide.none,
          ),
          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ExcludeSemantics(child: icon),
            const SizedBox(width: 10),
            Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
          ],
        ),
      ),
    );
  }
}

/// Le « G » multicolore de Google, dessine (pas de police ni d'image).
class _GoogleLogo extends StatelessWidget {
  final double size;
  const _GoogleLogo({required this.size});

  @override
  Widget build(BuildContext context) {
    return CustomPaint(size: Size.square(size), painter: _GooglePainter());
  }
}

class _GooglePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width * 0.2;
    final r = size.width / 2 - w / 2;
    final center = size.center(Offset.zero);
    final rect = Rect.fromCircle(center: center, radius: r);
    Paint stroke(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = w;
    double rad(double deg) => deg * math.pi / 180;

    canvas.drawArc(rect, rad(-150), rad(105), false, stroke(const Color(0xFFEA4335)));
    canvas.drawArc(rect, rad(148), rad(64), false, stroke(const Color(0xFFFBBC05)));
    canvas.drawArc(rect, rad(40), rad(110), false, stroke(const Color(0xFF34A853)));
    canvas.drawArc(rect, rad(0), rad(42), false, stroke(const Color(0xFF4285F4)));
    canvas.drawRect(
      Rect.fromLTWH(center.dx, center.dy - w / 2, r + w / 2, w),
      Paint()..color = const Color(0xFF4285F4),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Volet « Connectez-vous pour … » (mode invite : bouton +, onglet Moi,
/// J'aime, commentaires).
Future<void> showSignInSheet(BuildContext context, {required String reason}) {
  return showGnSheet<void>(
    context,
    builder: (sheetContext) => SheetContainer(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 20),
            Semantics(
              header: true,
              child: Text(
                'Connectez-vous pour $reason',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.3,
                  color: GeoNoteTheme.text,
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              "C'est gratuit et ça prend une minute.",
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
            ),
            const SizedBox(height: 24),
            AuthButtons(onBeforeEmail: () => Navigator.of(sheetContext).pop()),
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(sheetContext).pop(),
              style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textSecondary),
              child: const Text('Plus tard', style: TextStyle(fontSize: 15)),
            ),
          ],
        ),
      ),
    ),
  );
}
