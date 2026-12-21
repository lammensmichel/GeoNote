import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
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
        // Premier passage : on cree le compte, avec les memes
        // consentements que l'inscription par e-mail et un pseudo choisi
        // par la personne (jamais son nom Google, qui deviendrait public).
        var username = '';
        String? error;
        while (true) {
          if (!mounted) return;
          final chosen = await showSignUpConsentDialog(
            context,
            initialUsername: username,
            error: error,
            consented: error != null,
          );
          if (chosen == null) return;
          username = chosen;
          try {
            await auth.loginWithFirebase(idToken, acceptTerms: true, ageConfirmed: true, username: chosen);
            break;
          } on ApiException catch (e2) {
            if (e2.code != 'USERNAME_TAKEN') rethrow;
            if (!mounted) return;
            error = AppLocalizations.of(context).authErrorUsernameTaken;
          }
        }
      }
      widget.onSignedIn?.call();
    } on ExternalSignInCancelled {
      // Fenetre Google fermee : rien a faire.
    } on ExternalSignInException catch (e) {
      if (mounted) _showError(externalSignInMessage(AppLocalizations.of(context), e));
    } on ApiException catch (e) {
      if (mounted) _showError(authApiErrorMessage(AppLocalizations.of(context), e));
    } catch (_) {
      if (mounted) _showError(AppLocalizations.of(context).authErrorNoServer);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    showToast(context, message, duration: const Duration(seconds: 5));
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _AuthButton(
          label: t.authContinueApple,
          background: Colors.black,
          foreground: Colors.white,
          icon: const Icon(Icons.apple, size: 22, color: Colors.white),
          onPressed: () => showSoon(context),
        ),
        const SizedBox(height: 12),
        _AuthButton(
          label: t.authContinueGoogle,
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
          label: t.authContinueFacebook,
          // Bleu Facebook un peu plus fonce (#166FE5, celui de leur propre
          // bouton) : texte blanc a 4,7:1 au lieu de 4,2:1 avec #1877F2.
          background: const Color(0xFF166FE5),
          foreground: Colors.white,
          icon: const Icon(Icons.facebook, size: 22, color: Colors.white),
          onPressed: () => showSoon(context),
        ),
        const SizedBox(height: 12),
        _AuthButton(
          label: t.authContinueEmail,
          background: GeoNoteTheme.background,
          foreground: GeoNoteTheme.text,
          icon: const Icon(Icons.mail_outline_rounded, size: 22, color: GeoNoteTheme.text),
          onPressed: () => _openEmail(context),
        ),
      ],
    );
  }
}

/// Regle des pseudos de l'API (contrainte `username_format` de la table users).
final usernamePattern = RegExp(r'^[a-zA-Z0-9_]{3,30}$');

/// Creation d'un compte par Google : pseudo choisi par la personne et memes
/// cases que l'inscription par e-mail. Renvoie le pseudo si tout est rempli,
/// null si la personne annule. [error] s'affiche sous le pseudo (ex. deja
/// pris) ; [consented] garde les deux cases cochees quand on redemande.
Future<String?> showSignUpConsentDialog(
  BuildContext context, {
  String initialUsername = '',
  String? error,
  bool consented = false,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => SignUpConsentDialog(
      initialUsername: initialUsername,
      error: error,
      consented: consented,
    ),
  );
}

class SignUpConsentDialog extends StatefulWidget {
  final String initialUsername;
  final String? error;
  final bool consented;

  const SignUpConsentDialog({super.key, this.initialUsername = '', this.error, this.consented = false});

  @override
  State<SignUpConsentDialog> createState() => _SignUpConsentDialogState();
}

class _SignUpConsentDialogState extends State<SignUpConsentDialog> {
  late final TextEditingController _username = TextEditingController(text: widget.initialUsername);
  late String? _serverError = widget.error;
  late bool _ageConfirmed = widget.consented;
  late bool _acceptTerms = widget.consented;

  @override
  void dispose() {
    _username.dispose();
    super.dispose();
  }

  String get _value => _username.text.trim();
  bool get _usernameValid => usernamePattern.hasMatch(_value);

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final String? fieldError = _value.isNotEmpty && !_usernameValid ? t.consentUsernameInvalid : _serverError;
    final canCreate = _ageConfirmed && _acceptTerms && _usernameValid;
    return AlertDialog(
      title: Text(t.consentTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _username,
              autofocus: true,
              autocorrect: false,
              enableSuggestions: false,
              maxLength: 30,
              autofillHints: const [AutofillHints.newUsername],
              decoration: InputDecoration(
                labelText: t.emailUsername,
                helperText: t.consentUsernameHelp,
                helperMaxLines: 2,
                errorText: fieldError,
                errorMaxLines: 2,
              ),
              onChanged: (_) => setState(() => _serverError = null),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              value: _ageConfirmed,
              onChanged: (v) => setState(() => _ageConfirmed = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(t.consentAge),
            ),
            CheckboxListTile(
              value: _acceptTerms,
              onChanged: (v) => setState(() => _acceptTerms = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              contentPadding: EdgeInsets.zero,
              title: Text(t.consentTerms),
            ),
            const LegalLinkButton(),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(t.commonCancel),
        ),
        FilledButton(
          onPressed: canCreate ? () => Navigator.of(context).pop(_value) : null,
          child: Text(t.consentCreate),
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

/// Ce que l'invite voulait faire : donne le titre du volet de connexion.
/// Une phrase complete par action dans les fichiers de traduction (pas de
/// phrase a trous, l'ordre des mots change selon la langue).
enum SignInReason { profile, like, react, mystery, report, block, publish, comment }

String signInTitle(AppLocalizations t, SignInReason reason) {
  return switch (reason) {
    SignInReason.profile => t.signInTitleProfile,
    SignInReason.like => t.signInTitleLike,
    SignInReason.react => t.signInTitleReact,
    SignInReason.mystery => t.signInTitleMystery,
    SignInReason.report => t.signInTitleReport,
    SignInReason.block => t.signInTitleBlock,
    SignInReason.publish => t.signInTitlePublish,
    SignInReason.comment => t.signInTitleComment,
  };
}

/// Volet « Connectez-vous pour … » (mode invite : bouton +, onglet Moi,
/// J'aime, commentaires).
Future<void> showSignInSheet(BuildContext context, {required SignInReason reason}) {
  final t = AppLocalizations.of(context);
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
                signInTitle(t, reason),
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
            Text(
              t.signInSubtitle,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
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
              child: Text(t.signInLater, style: const TextStyle(fontSize: 15)),
            ),
          ],
        ),
      ),
    ),
  );
}
