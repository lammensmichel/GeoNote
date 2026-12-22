import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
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
  final t = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.blockTitle(username)),
      content: Text(t.blockMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
          child: Text(t.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
          child: Text(t.blockConfirm, style: const TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
  if (ok != true || !context.mounted) return false;
  try {
    await (block ?? ApiService().blockUser)(userId);
    if (context.mounted) showToast(context, t.blockDone(username));
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, t.blockFailed);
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
    final t = AppLocalizations.of(context);
    setState(() => _busy.add(id));
    try {
      await (widget.unblock ?? ApiService().unblockUser)(id);
      if (!mounted) return;
      setState(() => _users.removeWhere((u) => u['id'] == id));
      showToast(context, t.unblockDone(user['username'] as String? ?? t.someoneFallback));
    } catch (_) {
      if (mounted) showToast(context, t.unblockFailed);
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    Widget body;
    if (_loading) {
      body = const Padding(
        padding: EdgeInsets.all(24),
        child: Center(child: CircularProgressIndicator()),
      );
    } else if (_error) {
      body = Column(
        children: [
          Text(t.blockedListFailed, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
          TextButton(onPressed: _load, child: Text(t.commonRetry)),
        ],
      );
    } else if (_users.isEmpty) {
      body = Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(t.blockedListEmpty, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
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
                    child: Text(t.unblockAction),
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
            Text(t.settingsBlocked,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
            const SizedBox(height: 4),
            Text(t.blockedListHelp, style: const TextStyle(fontSize: 14, color: GeoNoteTheme.textSecondary)),
            const SizedBox(height: 12),
            body,
          ],
        ),
      ),
    );
  }
}
