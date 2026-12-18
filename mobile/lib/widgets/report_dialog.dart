import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
import '../services/api_service.dart';
import 'ui.dart';

/// Motifs de signalement (codes de l'API) et leur texte dans la langue de l'appli.
Map<String, String> _reasons(AppLocalizations t) => {
      'spam': t.reportReasonSpam,
      'harassment': t.reportReasonHarassment,
      'inappropriate': t.reportReasonInappropriate,
      'misinformation': t.reportReasonMisinformation,
      'other': t.reportReasonOther,
    };

/// Signaler une note : choix du motif, details facultatifs, envoi a l'API.
Future<void> showReportDialog(BuildContext context, String messageId) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  final t = AppLocalizations.of(context);
  final details = TextEditingController();
  String? reason;

  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(t.reportTitle),
        contentPadding: const EdgeInsets.fromLTRB(12, 16, 12, 0),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  t.reportWhy,
                  style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
                ),
              ),
              const SizedBox(height: 4),
              ..._reasons(t).entries.map((e) {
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
                  decoration: InputDecoration(hintText: t.reportDetailsHint),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
            child: Text(t.commonCancel),
          ),
          TextButton(
            onPressed: reason == null ? null : () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
            child: Text(t.reportSend, style: const TextStyle(fontWeight: FontWeight.w600)),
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
    result = t.reportSent;
  } on ApiException catch (e) {
    result = apiErrorMessage(t, e);
  } catch (_) {
    result = t.reportFailed;
  }
  messenger?.showSnackBar(SnackBar(content: Text(result)));
}

/// Confirmation avant de supprimer une de ses notes.
Future<bool> confirmDeleteNote(BuildContext context) async {
  final t = AppLocalizations.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(t.deleteNoteTitle),
      content: Text(t.deleteNoteMessage),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
          child: Text(t.commonCancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
          child: Text(t.commonDelete, style: const TextStyle(fontWeight: FontWeight.w600)),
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
    if (context.mounted) showToast(context, AppLocalizations.of(context).deleteNoteDone);
    return true;
  } catch (_) {
    if (context.mounted) showToast(context, AppLocalizations.of(context).deleteNoteFailed);
    return false;
  }
}
