import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../screens/email_auth_screen.dart';
import '../screens/legal_screen.dart';
import '../services/api_service.dart';
import '../services/external_sign_in.dart';
import 'ui.dart';

/// Les boutons de connexion de la maquette « Bienvenue ».
///
/// « Continuer avec Google » passe par Firebase Authentication puis
/// POST /auth/firebase. Apple et Facebook ne sont pas encore branches : ils
/// affichent « Bientôt disponible ». « Continuer avec un e-mail » ouvre la
/// connexion ou l'inscription par e-mail.
class AuthButtons extends StatefulWidget {
  /// Appele juste avant d'ouvrir l'ecran e-mail (ex. fermer un volet).
  final VoidCallback? onBeforeEmail;

  /// Appele une fois connecte par Google (ex. fermer un volet).
  final VoidCallback? onSignedIn;

  const AuthButtons({super.key, this.onBeforeEmail, this.onSignedIn});

  @override
  State<AuthButtons> createState() => _AuthButtonsState();
}

class _AuthButtonsState extends State<AuthButtons> {
  bool _googleBusy = false;

  void _openEmail(BuildContext context) {
    final navigator = Navigator.of(context);
    widget.onBeforeEmail?.call();
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const EmailAuthScreen()),
    );
  }

  Future<void> _signInWithGoogle() async {
    if (_googleBusy) return;
    final auth = context.read<AuthProvider>();
    setState(() => _googleBusy = true);
    try {
      final idToken = await auth.googleIdToken();
      try {
        await auth.loginWithFirebase(idToken);
      } on ApiException catch (e) {
        if (e.code != 'CONSENT_REQUIRED') rethrow;
        if (!mounted) return;
        // Premier passage : on cree le compte, avec les memes
        // consentements que l'inscription par e-mail.
        if (!await showSignUpConsentDialog(context)) return;
        await auth.loginWithFirebase(idToken, acceptTerms: true, ageConfirmed: true);
      }
      widget.onSignedIn?.call();
    } on ExternalSignInCancelled {
      // Fenetre Google fermee : rien a faire.
    } on ExternalSignInException catch (e) {
      _showError(e.message);
    } on ApiException catch (e) {
      _showError(_apiMessage(e));
    } catch (_) {
      _showError('Pas de connexion au serveur. Réessayez.');
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    showToast(context, message, duration: const Duration(seconds: 5));
  }

  static String _apiMessage(ApiException e) {
    switch (e.code) {
      case 'EXTERNAL_AUTH_DISABLED':
        return "La connexion Google n'est pas encore disponible.";
      case 'INVALID_TOKEN':
        return "Google n'a pas pu confirmer votre identité. Réessayez.";
      case 'EMAIL_IN_USE':
        return 'Un compte GeoNote existe déjà avec cet e-mail. '
            'Connectez-vous avec votre e-mail et votre mot de passe.';
      case 'EMAIL_REQUIRED':
        return "Votre compte Google ne fournit pas d'adresse e-mail.";
      case 'CONSENT_REQUIRED':
        return 'Acceptez les conditions et confirmez avoir 16 ans ou plus pour créer votre compte.';
      default:
        return e.message;
    }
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
          icon: _googleBusy
              ? const SizedBox.square(
                  dimension: 20,
                  child: CircularProgressIndicator(strokeWidth: 2.5, color: GeoNoteTheme.text),
                )
              : const _GoogleLogo(size: 20),
          onPressed: _signInWithGoogle,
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

/// Consentements demandes a la creation d'un compte par Google (memes cases
/// que l'inscription par e-mail). Renvoie true si les deux sont cochees.
Future<bool> showSignUpConsentDialog(BuildContext context) async {
  var ageConfirmed = false;
  var acceptTerms = false;
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => StatefulBuilder(
      builder: (dialogContext, setDialogState) => AlertDialog(
        title: const Text('Créer votre compte'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CheckboxListTile(
              value: ageConfirmed,
              onChanged: (v) => setDialogState(() => ageConfirmed = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text("J'ai 16 ans ou plus"),
            ),
            CheckboxListTile(
              value: acceptTerms,
              onChanged: (v) => setDialogState(() => acceptTerms = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: const Text("J'accepte les conditions d'utilisation et la politique de confidentialité"),
            ),
            const LegalLinkButton(),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: ageConfirmed && acceptTerms ? () => Navigator.of(dialogContext).pop(true) : null,
            child: const Text('Créer mon compte'),
          ),
        ],
      ),
    ),
  );
  return ok ?? false;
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
            AuthButtons(
              onBeforeEmail: () => Navigator.of(sheetContext).pop(),
              onSignedIn: () => Navigator.of(sheetContext).maybePop(),
            ),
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
