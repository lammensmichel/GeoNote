import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../services/api_service.dart';
import 'ui.dart';

/// Bloquer quelqu'un (ticket #5) : confirmation, appel a l'API, message.
/// Renvoie vrai si c'est fait ; l'appelant recharge alors la carte ou le fil.
/// [block] remplace l'appel a l'API (tests).
Future<bool> blockUserWithConfirm(
  BuildContext context,
  String userId,
  String username, {
  Future<void> Function(String userId)? block,
}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Bloquer $username ?'),
      content: const Text(
        'Vous ne verrez plus ses notes ni ses commentaires, et cette personne '
        'ne verra plus les vôtres. Elle n’en est pas prévenue.\n\n'
        'Vous pourrez la débloquer dans Moi → Réglages → Personnes bloquées.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
          child: const Text('Bloquer', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  try {
    await (block ?? ApiService().blockUser)(userId);
    if (context.mounted) showToast(context, '$username est bloqué·e');
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, "Le blocage n'a pas pu être enregistré. Réessayez.");
    return false;
  }
}

/// Ouvre la liste des personnes bloquées (Moi → Réglages).
Future<void> showBlockedUsersSheet(BuildContext context) {
  return showGnSheet<void>(context, builder: (_) => const BlockedUsersSheet());
}

/// Liste des personnes bloquées, avec « Débloquer ».
class BlockedUsersSheet extends StatefulWidget {
  /// Remplacent les appels a l'API (tests).
  final Future<List<Map<String, dynamic>>> Function()? loader;
  final Future<void> Function(String userId)? unblock;

  const BlockedUsersSheet({super.key, this.loader, this.unblock});

  @override
  State<BlockedUsersSheet> createState() => _BlockedUsersSheetState();
}

class _BlockedUsersSheetState extends State<BlockedUsersSheet> {
  List<Map<String, dynamic>> _users = [];
  bool _loading = true;
  bool _error = false;
  final Set<String> _busy = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final users = await (widget.loader ?? ApiService().getBlockedUsers)().timeout(const Duration(seconds: 15));
      if (mounted) setState(() => _users = users);
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _unblock(Map<String, dynamic> user) async {
    final id = user['id'] as String;
    setState(() => _busy.add(id));
    try {
      await (widget.unblock ?? ApiService().unblockUser)(id);
      if (!mounted) return;
      setState(() => _users.removeWhere((u) => u['id'] == id));
      showToast(context, '${user['username'] ?? 'Utilisateur'} est débloqué·e');
    } catch (_) {
      if (mounted) showToast(context, "Le déblocage n'a pas pu être enregistré. Réessayez.");
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_error) {
      body = Column(
        children: [
          const Text('La liste n’a pas pu être chargée.',
              style: TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
          TextButton(onPressed: _load, child: const Text('Réessayer')),
        ],
      );
    } else if (_users.isEmpty) {
      body = const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Text('Vous n’avez bloqué personne.',
            style: TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
      );
    } else {
      body = Column(
        children: [
          for (final u in _users)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  GnAvatar(name: u['username'] as String? ?? '?', size: 36),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(u['username'] as String? ?? '?',
                        style: const TextStyle(fontSize: 16, color: GeoNoteTheme.text)),
                  ),
                  TextButton(
                    onPressed: _busy.contains(u['id']) ? null : () => _unblock(u),
                    child: const Text('Débloquer'),
                  ),
                ],
              ),
            ),
        ],
      );
    }

    return SheetContainer(
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            const Text('Personnes bloquées',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
            const SizedBox(height: 4),
            const Text('Vous ne voyez pas leurs notes ni leurs commentaires, et elles ne voient pas les vôtres.',
                style: TextStyle(fontSize: 14, color: GeoNoteTheme.textSecondary)),
            const SizedBox(height: 12),
            body,
          ],
        ),
      ),
    );
  }
}
