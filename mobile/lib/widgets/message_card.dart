import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/message.dart';
import '../services/share_link.dart';
import 'ui.dart';

/// Carte d'une note dans « Autour de moi » (maquette « 3. Autour de moi »).
class MessageCard extends StatelessWidget {
  final Message message;
  final VoidCallback? onTap;
  final VoidCallback? onLike;
  final VoidCallback? onDelete;
  final VoidCallback? onReport;

  /// Bloquer l'auteur ; null = pas d'entree « Bloquer » (sa propre note).
  final VoidCallback? onBlock;
  final void Function(String hashtag)? onHashtagTap;
  final bool showDelete;

  const MessageCard({
    super.key,
    required this.message,
    this.onTap,
    this.onLike,
    this.onDelete,
    this.onReport,
    this.onBlock,
    this.onHashtagTap,
    this.showDelete = false,
  });

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final m = message;
    final dimmed = m.isLocked || m.isCapsulePending;
    return GnCard(
      onTap: onTap,
      semanticLabel: t.noteBy(m.username),
      side: m.isSponsored ? const BorderSide(color: GeoNoteTheme.border) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (m.isSponsored) SponsoredLabel(message: m),
          Row(
            children: [
              GnAvatar(name: m.username),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AuthorName(
                      message: m,
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GeoNoteTheme.text),
                    ),
                    Text(
                      messageMeta(t, m),
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                    ),
                  ],
                ),
              ),
              if (m.visibility != 'public')
                Tooltip(
                  message: m.visibility == 'friends' ? t.noteVisibleFriends : t.noteVisibleMe,
                  child: Icon(
                    m.visibility == 'friends' ? Icons.group_outlined : Icons.lock_outline,
                    size: 18,
                    color: GeoNoteTheme.textSecondary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (dimmed) ...[
                Icon(m.isLocked ? Icons.lock_outline : Icons.schedule, size: 18, color: GeoNoteTheme.textSecondary),
                const SizedBox(width: 6),
              ],
              Expanded(
                child: Text(
                  messagePreview(t, m),
                  style: TextStyle(
                    fontSize: 16,
                    height: 22 / 16,
                    color: dimmed ? GeoNoteTheme.textSecondary : GeoNoteTheme.text,
                  ),
                ),
              ),
            ],
          ),
          if (m.hashtags.isNotEmpty) ...[
            Wrap(
              spacing: 4,
              children: m.hashtags
                  .map((tag) => _HashtagChip(tag: tag, onTap: onHashtagTap == null ? null : () => onHashtagTap!(tag)))
                  .toList(),
            ),
          ],
          if (m.reactions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 10,
              children: m.reactions
                  .map((r) => Text(
                        '${r.emoji} ${r.count}',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          color: r.reacted ? GeoNoteTheme.accentText : GeoNoteTheme.textSecondary,
                        ),
                      ))
                  .toList(),
            ),
          ],
          const SizedBox(height: 4),
          Row(
            children: [
              _Counter(
                icon: Icons.favorite_border_rounded,
                count: m.likesCount,
                label: t.noteLikes,
                onTap: onLike,
              ),
              const SizedBox(width: 6),
              _Counter(
                icon: Icons.chat_bubble_outline_rounded,
                count: m.commentsCount,
                label: t.noteComments,
                onTap: onTap,
              ),
              const Spacer(),
              _MoreMenu(
                onShare: canShare(m) ? () => Share.share(shareTextFor(m, t)) : null,
                username: m.username,
                onReport: onReport,
                onBlock: onBlock,
                onDelete: showDelete ? onDelete : null,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HashtagChip extends StatelessWidget {
  final String tag;
  final VoidCallback? onTap;
  const _HashtagChip({required this.tag, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: AppLocalizations.of(context).noteTopic(tag),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GeoNoteTheme.minTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
            child: Text(
              '#$tag',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: GeoNoteTheme.accentText),
            ),
          ),
        ),
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  final IconData icon;
  final int count;
  final String label;
  final VoidCallback? onTap;

  const _Counter({required this.icon, required this.count, required this.label, this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: onTap != null,
      label: AppLocalizations.of(context).noteCounter(label, count),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(22),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: GeoNoteTheme.minTap, minWidth: GeoNoteTheme.minTap),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: GeoNoteTheme.textSecondary),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w500, color: GeoNoteTheme.textSecondary),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Menu « … » d'une note : Partager (notes publiques), Signaler, Bloquer, Supprimer.
class _MoreMenu extends StatelessWidget {
  final VoidCallback? onShare;
  final VoidCallback? onReport;
  final VoidCallback? onBlock;
  final String username;
  final VoidCallback? onDelete;

  const _MoreMenu({required this.username, this.onShare, this.onReport, this.onBlock, this.onDelete});

  @override
  Widget build(BuildContext context) {
    if (onShare == null && onReport == null && onBlock == null && onDelete == null) return const SizedBox.shrink();
    final t = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      tooltip: t.noteMoreOptions,
      icon: const Icon(Icons.more_horiz, color: GeoNoteTheme.textSecondary),
      onSelected: (v) {
        if (v == 'share') onShare?.call();
        if (v == 'report') onReport?.call();
        if (v == 'block') onBlock?.call();
        if (v == 'delete') onDelete?.call();
      },
      itemBuilder: (_) => [
        if (onShare != null) PopupMenuItem(value: 'share', child: Text(t.noteShare)),
        if (onReport != null) PopupMenuItem(value: 'report', child: Text(t.noteReport)),
        if (onBlock != null) PopupMenuItem(value: 'block', child: Text(t.noteBlockUser(username))),
        if (onDelete != null)
          PopupMenuItem(
            value: 'delete',
            child: Text(t.commonDelete, style: const TextStyle(color: GeoNoteTheme.error)),
          ),
      ],
    );
  }
}
