import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import 'ui.dart';

/// Volet « Votre position », montré avant que le téléphone ou le navigateur
/// pose sa propre question (#4). Vrai : « Autoriser la position » ; faux :
/// « Pas maintenant » ; null : fermé sans choisir.
Future<bool?> showLocationConsentSheet(BuildContext context) {
  return showGnSheet<bool>(context, builder: (_) => const LocationConsentSheet());
}

class LocationConsentSheet extends StatelessWidget {
  const LocationConsentSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    const body = TextStyle(fontSize: 15, height: 1.35, color: GeoNoteTheme.text);
    const small = TextStyle(fontSize: 13, height: 1.35, color: GeoNoteTheme.textSecondary);
    final points = [t.locationConsentForeground, t.locationConsentNote, t.locationConsentWithdraw];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.9),
      child: SheetContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            const Icon(Icons.location_on_outlined, size: 36, color: GeoNoteTheme.accentText),
            const SizedBox(height: 8),
            Semantics(
              header: true,
              child: Text(t.locationConsentTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
            ),
            const SizedBox(height: 12),
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(t.locationConsentIntro, style: body),
                    const SizedBox(height: 12),
                    for (final point in points)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(
                              width: 22,
                              child: Text('•', style: TextStyle(fontSize: 15, color: GeoNoteTheme.accentText)),
                            ),
                            Expanded(child: Text(point, style: small)),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(GeoNoteTheme.minTap),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
              ),
              child: Text(t.locationConsentAllow),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              style: TextButton.styleFrom(minimumSize: const Size.fromHeight(GeoNoteTheme.minTap)),
              child: Text(t.locationConsentLater),
            ),
            Text(t.locationConsentLaterHint, style: small, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
