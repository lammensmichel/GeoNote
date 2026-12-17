import 'package:flutter/material.dart';

import '../config/theme.dart';

/// Lien vers une note qu'on ne peut pas montrer (expiree, supprimee,
/// privee, masquee…). On ne dit jamais laquelle de ces raisons.
Future<void> showNoteGoneDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Cette note a disparu'),
      content: const Text("Elle n'est plus disponible. Découvrez les autres notes sur la carte."),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: GeoNoteTheme.accent),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Voir la carte'),
        ),
      ],
    ),
  );
}
