import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';

/// Lien vers une note qu'on ne peut pas montrer (expiree, supprimee,
/// privee, masquee…). On ne dit jamais laquelle de ces raisons.
Future<void> showNoteGoneDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) {
      final t = AppLocalizations.of(context);
      return AlertDialog(
        title: Text(t.noteGoneTitle),
        content: Text(t.noteGoneMessage),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: GeoNoteTheme.accent),
            onPressed: () => Navigator.of(context).pop(),
            child: Text(t.noteGoneSeeMap),
          ),
        ],
      );
    },
  );
}
