import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../widgets/ui.dart';
import 'legal_screen.dart';

/// Connexion ou inscription par e-mail (« Continuer avec un e-mail »).
class EmailAuthScreen extends StatefulWidget {
  final bool startWithRegister;

  const EmailAuthScreen({super.key, this.startWithRegister = false});

  @override
  State<EmailAuthScreen> createState() => _EmailAuthScreenState();
}

class _EmailAuthScreenState extends State<EmailAuthScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _usernameController = TextEditingController();
  late bool _isRegister = widget.startWithRegister;
  bool _obscurePassword = true;
  bool _submitting = false;
  bool _acceptTerms = false;
  bool _ageConfirmed = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _usernameController.dispose();
    super.dispose();
  }

  void _setMode(bool register) {
    if (register == _isRegister) return;
    setState(() {
      _isRegister = register;
      _error = null;
    });
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    final username = _usernameController.text.trim();

    if (_isRegister && username.isEmpty) {
      setState(() => _error = 'Choisissez un pseudo.');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Entrez une adresse e-mail valide.');
      return;
    }
    if (password.isEmpty) {
      setState(() => _error = 'Entrez votre mot de passe.');
      return;
    }
    if (_isRegister && password.length < 8) {
      setState(() => _error = 'Le mot de passe doit contenir au moins 8 caractères.');
      return;
    }
    if (_isRegister && !_ageConfirmed) {
      setState(() => _error = 'GeoNote est réservé aux 16 ans et plus.');
      return;
    }
    if (_isRegister && !_acceptTerms) {
      setState(() => _error = "Acceptez les conditions d'utilisation et la politique de confidentialité.");
      return;
    }

    setState(() {
      _error = null;
      _submitting = true;
    });

    try {
      final auth = context.read<AuthProvider>();
      if (_isRegister) {
        await auth.register(
          username: username,
          email: email,
          password: password,
          acceptTerms: _acceptTerms,
          ageConfirmed: _ageConfirmed,
        );
      } else {
        await auth.login(email: email, password: password);
      }
      // Connecte : on revient a l'appli (l'ecran d'accueil passe a la carte).
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Connexion impossible. Vérifiez votre réseau et réessayez.');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        leading: const BackButton(),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
          child: ContentWidth(
            maxWidth: GeoNoteTheme.maxContentWidth - 48,
            child: AutofillGroup(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      _isRegister ? 'Créer un compte' : 'Se connecter',
                      style: const TextStyle(
                        fontSize: 34,
                        height: 40 / 34,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.8,
                        color: GeoNoteTheme.text,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _isRegister
                        ? 'Quelques infos et vous pourrez laisser vos premières notes.'
                        : 'Avec votre adresse e-mail et votre mot de passe.',
                    style: const TextStyle(fontSize: 17, height: 1.35, color: GeoNoteTheme.textSecondary),
                  ),
                  const SizedBox(height: 24),
                  _ModeToggle(isRegister: _isRegister, onChanged: _setMode),
                  const SizedBox(height: 20),
                  if (_isRegister) ...[
                    _Field(
                      controller: _usernameController,
                      label: 'Pseudo',
                      autofill: AutofillHints.newUsername,
                      textInputAction: TextInputAction.next,
                    ),
                    const SizedBox(height: 12),
                  ],
                  _Field(
                    controller: _emailController,
                    label: 'Adresse e-mail',
                    autofill: AutofillHints.email,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                  _Field(
                    controller: _passwordController,
                    label: 'Mot de passe',
                    autofill: _isRegister ? AutofillHints.newPassword : AutofillHints.password,
                    obscure: _obscurePassword,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _submit(),
                    suffix: IconButton(
                      tooltip: _obscurePassword ? 'Afficher le mot de passe' : 'Masquer le mot de passe',
                      icon: Icon(
                        _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                        color: GeoNoteTheme.textSecondary,
                      ),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                  if (_isRegister) ...[
                    const SizedBox(height: 12),
                    _ConsentTile(
                      value: _ageConfirmed,
                      label: "J'ai 16 ans ou plus",
                      onChanged: (v) => setState(() => _ageConfirmed = v),
                    ),
                    _ConsentTile(
                      value: _acceptTerms,
                      label: "J'accepte les conditions d'utilisation et la politique de confidentialité",
                      onChanged: (v) => setState(() => _acceptTerms = v),
                    ),
                    const LegalLinkButton(),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 16),
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        _error!,
                        style: const TextStyle(fontSize: 15, color: GeoNoteTheme.error),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    height: 54,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submit,
                      child: _submitting
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                            )
                          : Text(_isRegister ? 'Créer mon compte' : 'Se connecter'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeToggle extends StatelessWidget {
  final bool isRegister;
  final ValueChanged<bool> onChanged;

  const _ModeToggle({required this.isRegister, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    Widget tab(String label, bool register) {
      final selected = isRegister == register;
      return Expanded(
        child: Semantics(
          selected: selected,
          button: true,
          child: GestureDetector(
            onTap: () => onChanged(register),
            behavior: HitTestBehavior.opaque,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                boxShadow:
                    selected ? const [BoxShadow(color: Color(0x14000000), blurRadius: 6, offset: Offset(0, 2))] : null,
              ),
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: selected ? GeoNoteTheme.text : GeoNoteTheme.textSecondary,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: GeoNoteTheme.background,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          tab('Se connecter', false),
          tab("S'inscrire", true),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String autofill;
  final TextInputType? keyboardType;
  final bool obscure;
  final TextInputAction? textInputAction;
  final Widget? suffix;
  final ValueChanged<String>? onSubmitted;

  const _Field({
    required this.controller,
    required this.label,
    required this.autofill,
    this.keyboardType,
    this.obscure = false,
    this.textInputAction,
    this.suffix,
    this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscure,
      autocorrect: false,
      enableSuggestions: !obscure,
      textInputAction: textInputAction,
      onSubmitted: onSubmitted,
      autofillHints: [autofill],
      style: const TextStyle(fontSize: 17, color: GeoNoteTheme.text),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: GeoNoteTheme.textSecondary),
        floatingLabelStyle: const TextStyle(color: GeoNoteTheme.accentText),
        suffixIcon: suffix,
      ),
    );
  }
}

class _ConsentTile extends StatelessWidget {
  final bool value;
  final String label;
  final ValueChanged<bool> onChanged;

  const _ConsentTile({required this.value, required this.label, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      value: value,
      onChanged: (v) => onChanged(v ?? false),
      controlAffinity: ListTileControlAffinity.leading,
      contentPadding: EdgeInsets.zero,
      title: Text(label, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.text)),
    );
  }
}
