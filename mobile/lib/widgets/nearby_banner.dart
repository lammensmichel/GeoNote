import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../providers/messages_provider.dart';

/// « 5 km », « 800 m ».
String formatRadius(int meters) => meters < 1000 ? '$meters m' : '${(meters / 1000).round()} km';

/// Zoom de la carte pour voir jusqu'a [meters] autour du centre, quand il y a
/// [halfSizePx] pixels entre le centre et le bord.
double zoomForDistance(double meters, double latitude, double halfSizePx) {
  // Metres par pixel au zoom 0 a l'equateur (tuiles de 256 px).
  const metersPerPixel = 156543.03392;
  final zoom = math.log(metersPerPixel * math.cos(latitude * math.pi / 180) * halfSizePx / meters) / math.ln2;
  return zoom.clamp(3.0, 15.0).toDouble();
}

/// Bandeau quand il y a peu de notes ici : dit jusqu'ou on a cherche et invite
/// a ecrire. A afficher si [NearbyNotes.isSparse].
class NearbyBanner extends StatelessWidget {
  final NearbyNotes notes;
  final VoidCallback onWrite;

  /// « Voir les notes » (carte) : dezoome jusqu'aux notes trouvees.
  final VoidCallback? onShowAll;

  const NearbyBanner({super.key, required this.notes, required this.onWrite, this.onShowAll});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final radius = formatRadius(notes.radius);
    final empty = notes.messages.isEmpty;
    return Container(
      decoration: BoxDecoration(
        color: GeoNoteTheme.surface,
        borderRadius: BorderRadius.circular(GeoNoteTheme.radiusCard),
        boxShadow: GeoNoteTheme.cardShadow,
      ),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            notes.nobodyHere ? t.nearbyBeFirst : t.nearbyFewNotes,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: GeoNoteTheme.text),
          ),
          const SizedBox(height: 2),
          Text(
            empty ? t.nearbyNoneWithin(radius) : t.nearbyWidened(radius),
            style: const TextStyle(fontSize: 14, color: GeoNoteTheme.textSecondary),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              FilledButton(
                onPressed: onWrite,
                style: FilledButton.styleFrom(textStyle: _buttonText),
                child: Text(t.navCompose),
              ),
              if (onShowAll != null && !empty)
                TextButton(
                  onPressed: onShowAll,
                  style: TextButton.styleFrom(textStyle: _buttonText),
                  child: Text(t.nearbyShowNotes),
                ),
            ],
          ),
        ],
      ),
    );
  }

  static const _buttonText = TextStyle(fontSize: 15, fontWeight: FontWeight.w600);
}
