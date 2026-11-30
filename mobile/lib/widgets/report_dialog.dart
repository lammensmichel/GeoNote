import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../services/api_service.dart';
import 'ui.dart';

const Map<String, String> _reasons = {
  'spam': 'Spam',
  'harassment': 'Harcèlement',
  'inappropriate': 'Contenu inapproprié',
  'misinformation': 'Désinformation',
  'other': 'Autre',
};

/// Signaler une note : choix du motif, details facultatifs, envoi a l'API.
Future<void> showReportDialog(BuildContext context, String messageId) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final details = TextEditingController();
  String? reason;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: const Text('Signaler cette note'),
        contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'Pour quelle raison ?',
                  style: TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
                ),
              ),
              const SizedBox(height: 4),
              ..._reasons.entries.map((e) {
                final selected = reason == e.key;
                return Semantics(
                  selected: selected,
                  inMutuallyExclusiveGroup: true,
                  child: ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12),
                    leading: Icon(
                      selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                      color: selected ? GeoNoteTheme.accentText : GeoNoteTheme.textSecondary,
                    ),
                    title: Text(e.value, style: const TextStyle(fontSize: 16)),
                    onTap: () => setState(() => reason = e.key),
                  ),
                );
              }),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: TextField(
                  controller: details,
                  maxLines: 2,
                  maxLength: 500,
                  decoration: const InputDecoration(hintText: 'Détails (facultatif)'),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: reason == null ? null : () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
            child: const Text('Signaler', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    ),
  );

  final text = details.text.trim();
  details.dispose();
  if (confirmed != true || reason == null) return;

  String result;
  try {
    await ApiService().reportMessage(messageId, reason!, description: text);
    result = 'Signalement envoyé, merci.';
  } on ApiException catch (e) {
    result = e.message;
  } catch (_) {
    result = "Le signalement n'a pas pu être envoyé. Réessayez.";
  }
  messenger?.showSnackBar(SnackBar(content: Text(result)));
}

/// Confirmation avant de supprimer une de ses notes.
Future<bool> confirmDeleteNote(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: const Text('Supprimer cette note ?'),
      content: const Text('Elle disparaîtra de la carte pour tout le monde.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
          child: const Text('Annuler'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
          child: const Text('Supprimer', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Supprime une note (apres confirmation). Renvoie vrai si c'est fait.
Future<bool> deleteNoteWithConfirm(BuildContext context, String messageId) async {
  if (!await confirmDeleteNote(context)) return false;
  if (!context.mounted) return false;
  try {
    await ApiService().deleteMessage(messageId);
    if (context.mounted) showToast(context, 'Note supprimée');
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, "La note n'a pas pu être supprimée. Réessayez.");
    return false;
  }
}
