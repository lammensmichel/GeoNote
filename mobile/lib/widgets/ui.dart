import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/message.dart';

// Petites briques d'interface communes a tous les ecrans (maquette refonte).

/// Centre le contenu et limite sa largeur sur grand ecran (web, ordinateur).
class ContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const ContentWidth({
    super.key,
    required this.child,
    this.maxWidth = GeoNoteTheme.maxContentWidth,
  });

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}

/// Avatar rond avec l'initiale du pseudo, couleur stable par pseudo.
class GnAvatar extends StatelessWidget {
  final String name;
  final double size;
  final Color? color;

  const GnAvatar({super.key, required this.name, this.size = 36, this.color});

  @override
  Widget build(BuildContext context) {
    final initial = name.isNotEmpty ? name.characters.first.toUpperCase() : '?';
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: color ?? GeoNoteTheme.avatarColorFor(name),
          shape: BoxShape.circle,
        ),
        child: Text(
          initial,
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
            fontSize: size * 0.42,
            height: 1,
          ),
        ),
      ),
    );
  }
}

/// Carte blanche arrondie (20).
class GnCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final String? semanticLabel;

  /// Bordure fine (ex. note sponsorisee) ; null = aucune.
  final BorderSide? side;

  const GnCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.semanticLabel,
    this.side,
  });

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(GeoNoteTheme.radiusCard);
    return Semantics(
      label: semanticLabel,
      button: onTap != null,
      child: Material(
        color: GeoNoteTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: radius, side: side ?? BorderSide.none),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

/// Bouton rond qui n'a qu'une icone : toujours un libelle (tooltip).
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double size;
  final Color background;
  final Color iconColor;
  final bool shadow;
  final double iconSize;

  const RoundIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.size = GeoNoteTheme.minTap,
    this.background = GeoNoteTheme.surface,
    this.iconColor = GeoNoteTheme.text,
    this.shadow = false,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        excludeSemantics: true,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: shadow ? GeoNoteTheme.floatingShadow : null,
          ),
          child: Material(
            color: background,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onPressed,
              child: SizedBox(
                width: size,
                height: size,
                child: Icon(icon, size: iconSize, color: iconColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Etat vide ou d'erreur : icone, titre, texte, et bouton (« Reessayer »).
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: GeoNoteTheme.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: GeoNoteTheme.accent),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: GeoNoteTheme.text,
            ),
          ),
          if (message != null) ...[
            const SizedBox(height: 6),
            Text(
              message!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                height: 1.35,
                color: GeoNoteTheme.textSecondary,
              ),
            ),
          ],
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 20),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(
                minimumSize: const Size(160, 48),
                shape: const StadiumBorder(),
                textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
              ),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}

/// Grand titre d'ecran (« Autour de moi », « Activite ») avec surtitre.
class ScreenHeader extends StatelessWidget {
  final String? overline;
  final String title;
  final Widget? trailing;

  const ScreenHeader({super.key, this.overline, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (overline != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Text(
                    overline!.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: GeoNoteTheme.textSecondary,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
              Semantics(
                header: true,
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 34,
                    height: 40 / 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.8,
                    color: GeoNoteTheme.text,
                  ),
                ),
              ),
            ],
          ),
        ),
        if (trailing != null) trailing!,
      ],
    );
  }
}

/// Poignee en haut des volets.
class SheetHandle extends StatelessWidget {
  const SheetHandle({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 5,
        decoration: BoxDecoration(
          color: GeoNoteTheme.handle,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }
}

/// Fond blanc arrondi en haut pour les volets, centre sur grand ecran.
class SheetContainer extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const SheetContainer({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.fromLTRB(20, 8, 20, 20),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: GeoNoteTheme.surface,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(GeoNoteTheme.radiusSheet),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Ouvre un volet du bas aux couleurs de GeoNote (largeur max 480).
Future<T?> showGnSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    constraints: const BoxConstraints(maxWidth: GeoNoteTheme.maxContentWidth),
    builder: builder,
  );
}

/// Message discret en bas de l'ecran.
void showToast(BuildContext context, String text, {Duration duration = const Duration(seconds: 2)}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text), duration: duration));
}

/// Pour les connexions Apple et Facebook, pas encore branchees.
void showSoon(BuildContext context) => showToast(context, AppLocalizations.of(context).commonSoon);

// ---- Textes ----

/// « à l'instant », « il y a 12 min », « il y a 2 h », « il y a 3 j », « le 2 nov. »
/// (NL « 12 min geleden », EN « 12 min ago », « on Nov 2 » : mois en lettres,
/// pour qu'un 02/11 ne se lise pas 11 février en anglais).
String timeAgo(AppLocalizations t, DateTime date, {DateTime? now}) {
  final diff = (now ?? DateTime.now()).difference(date);
  if (diff.inMinutes < 1) return t.timeJustNow;
  if (diff.inMinutes < 60) return t.timeMinutesAgo(diff.inMinutes);
  if (diff.inHours < 24) return t.timeHoursAgo(diff.inHours);
  if (diff.inDays < 7) return t.timeDaysAgo(diff.inDays);
  return t.timeOnDate(DateFormat.MMMd(t.localeName).format(date));
}

/// « à 80 m », « à 1,2 km » (EN « 1.2 km away »).
String distanceLabel(AppLocalizations t, double meters) {
  if (meters < 1000) return t.distanceAway('${meters.round()} m');
  final km = NumberFormat('0.0', t.localeName).format(meters / 1000);
  return t.distanceAway('$km km');
}

/// « novembre 2026 » (NL « november 2026 », EN « November 2026 »). Les noms
/// de mois viennent d'intl, charges par flutter_localizations au demarrage.
String monthYear(AppLocalizations t, DateTime date) => DateFormat.yMMMM(t.localeName).format(date);

/// Duree courte : « 3j 4h », « 2h 5min », « 12min » (NL « 3d 4u », EN « 3d 4h »).
String shortDuration(AppLocalizations t, Duration d) {
  if (d.inDays > 0) return t.durationDaysHours(d.inDays, d.inHours % 24);
  if (d.inHours > 0) return t.durationHoursMinutes(d.inHours, d.inMinutes % 60);
  return t.durationMinutes(d.inMinutes);
}

/// Temps avant l'ouverture d'une capsule, « ouverte » si l'heure est passee.
String capsuleCountdown(AppLocalizations t, Message m, {DateTime? now}) {
  if (m.scheduledAt == null) return '';
  final left = m.scheduledAt!.difference(now ?? DateTime.now());
  if (left.isNegative) return t.capsuleOpened;
  return shortDuration(t, left);
}

/// Ligne d'infos d'une note : « à 80 m · il y a 12 min · expire dans 5h ».
String messageMeta(AppLocalizations t, Message m, {DateTime? now}) {
  final at = now ?? DateTime.now();
  final left = m.expiresAt?.difference(at);
  final pending = m.isCapsule && m.scheduledAt != null && at.isBefore(m.scheduledAt!);
  final parts = <String>[
    if (m.distanceMeters != null) distanceLabel(t, m.distanceMeters!),
    timeAgo(t, m.createdAt, now: at),
    if (m.isMystery) t.metaMystery,
    if (pending) t.metaCapsuleOpensIn(capsuleCountdown(t, m, now: at)),
    if (m.isCapsule && !pending) t.metaCapsule,
    if (!m.isMystery && !m.isCapsule && left != null && !left.isNegative)
      t.metaExpiresIn(left.inHours > 0 ? t.durationHours(left.inHours) : t.durationMinutes(left.inMinutes)),
  ];
  return parts.join(' · ');
}

/// Texte affichable d'une note (mystere verrouille, capsule pas encore ouverte).
String messagePreview(AppLocalizations t, Message m, {DateTime? now}) {
  if (m.isLocked) {
    return m.teaser.isNotEmpty ? m.teaser : t.previewMysteryLocked;
  }
  // Une seule heure pour le test et le compte a rebours (jamais « ouverture dans ouverte »).
  final at = now ?? DateTime.now();
  if (m.isCapsule && m.scheduledAt != null && at.isBefore(m.scheduledAt!)) {
    return t.previewCapsulePending(capsuleCountdown(t, m, now: at));
  }
  return m.content;
}

/// Badge « GeoNote » a cote du nom du compte officiel (contenu de depart).
class OfficialBadge extends StatelessWidget {
  const OfficialBadge({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).officialBadgeSemantics,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: GeoNoteTheme.accentSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.verified_rounded, size: 13, color: GeoNoteTheme.accentText),
            SizedBox(width: 3),
            Text('GeoNote',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: GeoNoteTheme.accentText)),
          ],
        ),
      ),
    );
  }
}

/// Texte de l'etiquette d'une note sponsorisee : « Sponsorise · commerce ».
String sponsoredText(AppLocalizations t, Message m) {
  final name = m.advertiserName.trim();
  return name.isEmpty ? t.sponsoredLabelShort : t.sponsoredLabel(name);
}

/// Etiquette sobre au-dessus d'une note sponsorisee (fil et fiche de la note).
/// Toujours visible : une note payee ne s'affiche jamais sans elle.
class SponsoredLabel extends StatelessWidget {
  final Message message;
  const SponsoredLabel({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final text = sponsoredText(AppLocalizations.of(context), message);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          const Icon(Icons.storefront_outlined, size: 15, color: GeoNoteTheme.textSecondary),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.2,
                color: GeoNoteTheme.textSecondary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Nom de l'auteur d'une note, suivi du badge « GeoNote » pour le compte officiel.
class AuthorName extends StatelessWidget {
  final Message message;
  final TextStyle style;
  const AuthorName({super.key, required this.message, required this.style});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(child: Text(message.username, overflow: TextOverflow.ellipsis, style: style)),
        if (message.authorOfficial) ...[
          const SizedBox(width: 6),
          const OfficialBadge(),
        ],
      ],
    );
  }
}

/// Logo GeoNote : carre arrondi orange avec un repere et deux lignes.
class BrandLogo extends StatelessWidget {
  final double size;
  const BrandLogo({super.key, this.size = 88});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'GeoNote',
      image: true,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: GeoNoteTheme.accent,
          borderRadius: BorderRadius.circular(size * 24 / 88),
          boxShadow: const [
            BoxShadow(color: Color(0x47F2542D), blurRadius: 30, offset: Offset(0, 12)),
          ],
        ),
        child: Center(
          child: CustomPaint(
            size: Size.square(size / 2),
            painter: _PinNotePainter(),
          ),
        ),
      ),
    );
  }
}

class _PinNotePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Trace en coordonnees 24x24 (meme dessin que la maquette).
    final s = size.width / 24;
    final paint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final pin = Path()
      ..moveTo(12 * s, 21 * s)
      ..cubicTo(12 * s, 21 * s, 5 * s, 14.8 * s, 5 * s, 9.5 * s)
      ..arcToPoint(Offset(19 * s, 9.5 * s), radius: Radius.circular(7 * s))
      ..cubicTo(19 * s, 14.8 * s, 12 * s, 21 * s, 12 * s, 21 * s)
      ..close();
    canvas.drawPath(pin, paint);
    canvas.drawLine(Offset(9.5 * s, 9.5 * s), Offset(14.5 * s, 9.5 * s), paint);
    canvas.drawLine(Offset(9.5 * s, 12 * s), Offset(12.5 * s, 12 * s), paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
