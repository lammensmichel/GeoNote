import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/contact.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import 'ui.dart';

/// Version des « Règles de GeoNote » montrées ici. À changer en même temps
/// que `model.RulesVersion` (backend) et le texte des règles (ARB, rules*) :
/// chacun doit alors les accepter de nouveau.
const String kRulesVersion = '2026-12';

/// Montre les règles une fois, avant la première note ou le premier
/// commentaire (#88). Renvoie vrai si elles sont (déjà) acceptées : on peut
/// alors publier. « Plus tard » renvoie faux et ne publie rien.
Future<bool> ensureRulesAccepted(BuildContext context) async {
  final auth = context.read<AuthProvider>();
  if (auth.rulesAccepted) return true;
  final accepted = await showRulesSheet(
    context,
    onAccept: () => auth.acceptRules(kRulesVersion),
  );
  return accepted ?? false;
}

/// Volet des règles. Avec [onAccept] : boutons « J'accepte les règles » et
/// « Plus tard » (renvoie vrai une fois l'accord enregistré). Sans : simple
/// lecture depuis Réglages, bouton « Fermer ».
Future<bool?> showRulesSheet(BuildContext context, {Future<void> Function()? onAccept}) {
  return showGnSheet<bool>(
    context,
    builder: (_) => RulesSheet(onAccept: onAccept),
  );
}

class RulesSheet extends StatefulWidget {
  final Future<void> Function()? onAccept;

  const RulesSheet({super.key, this.onAccept});

  @override
  State<RulesSheet> createState() => _RulesSheetState();
}

class _RulesSheetState extends State<RulesSheet> {
  bool _saving = false;
  bool _failed = false;

  Future<void> _accept() async {
    final onAccept = widget.onAccept;
    if (onAccept == null || _saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    try {
      await onAccept();
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final rules = [
      t.rulesItemRespect,
      t.rulesItemPrivacy,
      t.rulesItemSafety,
      t.rulesItemSpam,
      t.rulesItemPlace,
    ];
    const body = TextStyle(fontSize: 15, height: 1.35, color: GeoNoteTheme.text);
    const small = TextStyle(fontSize: 13, height: 1.35, color: GeoNoteTheme.textSecondary);

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      child: SheetContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(t.rulesTitle,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(t.rulesIntro, style: small),
                    const SizedBox(height: 12),
                    for (var i = 0; i < rules.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 26,
                              child: Text('${i + 1}.',
                                  style: const TextStyle(
                                      fontSize: 15, fontWeight: FontWeight.w700, color: GeoNoteTheme.accentText)),
                            ),
                            Expanded(child: Text(rules[i], style: body)),
                          ],
                        ),
                      ),
                    const SizedBox(height: 4),
                    Text(t.rulesAutomatic, style: small),
                    const SizedBox(height: 8),
                    Text(t.rulesContact(kContactEmail), style: small),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_failed) ...[
              Text(t.rulesAcceptFailed,
                  style: const TextStyle(fontSize: 14, color: GeoNoteTheme.error), textAlign: TextAlign.center),
              const SizedBox(height: 8),
            ],
            if (widget.onAccept != null) ...[
              FilledButton(
                onPressed: _saving ? null : _accept,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(GeoNoteTheme.minTap),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(t.rulesAccept),
              ),
              const SizedBox(height: 4),
              TextButton(
                onPressed: _saving ? null : () => Navigator.pop(context, false),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(GeoNoteTheme.minTap)),
                child: Text(t.rulesLater),
              ),
            ] else
              TextButton(
                onPressed: () => Navigator.pop(context),
                style: TextButton.styleFrom(minimumSize: const Size.fromHeight(GeoNoteTheme.minTap)),
                child: Text(t.rulesClose),
              ),
          ],
        ),
      ),
    );
  }
}
