import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
import '../models/message.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/share_link.dart';
import 'auth_buttons.dart';
import 'block_actions.dart';
import 'report_dialog.dart';
import 'rules_sheet.dart';
import 'ui.dart';

/// Ouvre le detail d'une note (reactions, commentaires, signalement…).
Future<void> showMessageSheet(BuildContext context, Message message, {VoidCallback? onRefresh}) {
  return showGnSheet<void>(
    context,
    builder: (_) => MessagePopup(message: message, onRefresh: onRefresh),
  );
}

/// Detail d'une note dans un volet.
class MessagePopup extends StatefulWidget {
  final Message message;
  final VoidCallback? onRefresh;

  const MessagePopup({super.key, required this.message, this.onRefresh});

  @override
  State<MessagePopup> createState() => _MessagePopupState();
}

class _MessagePopupState extends State<MessagePopup> {
  final ApiService _api = ApiService();
  final _commentController = TextEditingController();
  List<Map<String, dynamic>> _comments = [];
  bool _loadingComments = true;
  bool _commentsError = false;
  bool _sendingComment = false;
  bool _unlocking = false;
  String? _unlockedContent;
  String? _notice;

  static const List<String> _emojis = [
    '❤️', // coeur
    '\u{1F602}', // rire
    '\u{1F62E}', // surprise
    '\u{1F622}', // triste
    '\u{1F525}', // feu
    '\u{1F44F}', // bravo
  ];
  late List<ReactionSummary> _reactions = List.of(widget.message.reactions);

  Message get m => widget.message;

  @override
  void initState() {
    super.initState();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  bool _requireLogin(SignInReason reason) {
    if (context.read<AuthProvider>().isLoggedIn) return true;
    showSignInSheet(context, reason: reason);
    return false;
  }

  Future<void> _loadComments() async {
    setState(() {
      _loadingComments = true;
      _commentsError = false;
    });
    try {
      final comments = await _api.getComments(m.id).timeout(const Duration(seconds: 15));
      if (mounted) setState(() => _comments = comments);
    } catch (_) {
      if (mounted) setState(() => _commentsError = true);
    } finally {
      if (mounted) setState(() => _loadingComments = false);
    }
  }

  Future<void> _toggleReaction(String emoji) async {
    if (!_requireLogin(SignInReason.react)) return;
    HapticFeedback.lightImpact();
    final old = List<ReactionSummary>.of(_reactions);
    setState(() {
      final i = _reactions.indexWhere((r) => r.emoji == emoji);
      if (i < 0) {
        _reactions.add(ReactionSummary(emoji: emoji, count: 1, reacted: true));
      } else {
        final r = _reactions[i];
        if (r.reacted && r.count <= 1) {
          _reactions.removeAt(i);
        } else {
          _reactions[i] = ReactionSummary(emoji: emoji, count: r.count + (r.reacted ? -1 : 1), reacted: !r.reacted);
        }
      }
    });
    try {
      final result = await _api.toggleReaction(m.id, emoji);
      final data = result['reactions'] as List<dynamic>? ?? [];
      if (mounted) {
        setState(() => _reactions = data.map((e) => ReactionSummary.fromJson(e as Map<String, dynamic>)).toList());
      }
      widget.onRefresh?.call();
    } catch (_) {
      if (mounted) setState(() => _reactions = old);
    }
  }

  Future<void> _unlockMystery() async {
    if (!_requireLogin(SignInReason.mystery)) return;
    setState(() {
      _unlocking = true;
      _notice = null;
    });
    final t = AppLocalizations.of(context);
    final tooFar = t.mysteryTooFar(m.mysteryRadius);
    try {
      final location = await LocationService.getCurrentLocation(userAction: true);
      if (location == null) {
        if (mounted) setState(() => _notice = t.mysteryNeedLocation);
        return;
      }
      final result = await _api.unlockMystery(m.id, location.latitude, location.longitude);
      if (!mounted) return;
      final unlocked = result['unlocked'] as bool? ?? false;
      if (unlocked && result['message'] != null) {
        final msg = result['message'] as Map<String, dynamic>;
        setState(() => _unlockedContent = msg['content'] as String?);
        widget.onRefresh?.call();
      } else {
        setState(() => _notice = tooFar);
      }
    } on ApiException catch (e) {
      // L'API cherche la note a moins de 1 km de la personne : au-dela (note
      // trouvee par une recherche elargie), elle repond 404.
      final farAway = e.statusCode == 404 && (m.distanceMeters ?? 0) > 1000;
      if (mounted) setState(() => _notice = farAway ? tooFar : apiErrorMessage(t, e));
    } catch (_) {
      if (mounted) setState(() => _notice = t.mysteryOpenFailed);
    } finally {
      if (mounted) setState(() => _unlocking = false);
    }
  }

  Future<void> _addComment() async {
    final content = _commentController.text.trim();
    if (content.isEmpty || _sendingComment) return;
    // « Règles de GeoNote » acceptées une fois, avant le premier commentaire (#88).
    if (!await ensureRulesAccepted(context) || !mounted) return;
    final t = AppLocalizations.of(context);
    final failed = t.noteCommentSendFailed;
    setState(() => _sendingComment = true);
    try {
      await _api.addComment(m.id, content);
      _commentController.clear();
      await _loadComments();
      widget.onRefresh?.call();
    } on ApiException catch (e) {
      // Refused by the rules (#88): say why and keep the text so it can be fixed.
      final refused = e.code == 'CONTENT_NOT_ALLOWED' ||
          e.code == 'CONTACT_NOT_ALLOWED' ||
          e.code == 'RULES_NOT_ACCEPTED' ||
          e.code == 'ACCOUNT_BANNED';
      if (mounted && e.code == 'RULES_NOT_ACCEPTED') context.read<AuthProvider>().markRulesNotAccepted();
      if (mounted) setState(() => _notice = refused ? apiErrorMessage(t, e) : failed);
    } catch (_) {
      if (mounted) setState(() => _notice = failed);
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  Future<void> _deleteComment(String id) async {
    final failed = AppLocalizations.of(context).noteCommentDeleteFailed;
    try {
      await _api.deleteComment(id);
      await _loadComments();
      widget.onRefresh?.call();
    } catch (_) {
      if (mounted) setState(() => _notice = failed);
    }
  }

  Future<void> _blockAuthor() async {
    if (!_requireLogin(SignInReason.block)) return;
    final done = await blockUserWithConfirm(context, m.userId, m.username);
    if (done && mounted) {
      widget.onRefresh?.call();
      Navigator.pop(context);
    }
  }

  Future<void> _blockCommenter(Map<String, dynamic> comment) async {
    final done = await blockUserWithConfirm(
      context,
      comment['user_id'] as String,
      comment['username'] as String? ?? AppLocalizations.of(context).someoneFallback,
    );
    if (done && mounted) {
      await _loadComments();
      widget.onRefresh?.call();
    }
  }

  Future<void> _deleteNote() async {
    final done = await deleteNoteWithConfirm(context, m.id);
    if (done && mounted) {
      widget.onRefresh?.call();
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final auth = context.watch<AuthProvider>();
    final isOwn = auth.user?.id == m.userId;
    final media = MediaQuery.of(context);
    final locked = m.isLocked && _unlockedContent == null;

    return Container(
      constraints: BoxConstraints(maxHeight: media.size.height * 0.85),
      decoration: const BoxDecoration(
        color: GeoNoteTheme.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(GeoNoteTheme.radiusSheet)),
      ),
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            const SheetHandle(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (m.isSponsored) SponsoredLabel(message: m),
                    Row(
                      children: [
                        GnAvatar(name: m.username, size: 40),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AuthorName(
                                  message: m,
                                  style: const TextStyle(
                                      fontSize: 16, fontWeight: FontWeight.w600, color: GeoNoteTheme.text)),
                              Text(
                                [
                                  messageMeta(t, m),
                                  if (m.visibility == 'friends') t.noteMetaFriends,
                                  if (m.visibility == 'private') t.noteMetaPrivate,
                                  if (m.isMystery) t.noteOpenings(m.unlocksCount),
                                ].join(' · '),
                                style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: t.noteMoreOptions,
                          icon: const Icon(Icons.more_horiz, color: GeoNoteTheme.textSecondary),
                          onSelected: (v) {
                            if (v == 'share') Share.share(shareTextFor(m, t));
                            if (v == 'report' && _requireLogin(SignInReason.report)) showReportDialog(context, m.id);
                            if (v == 'block') _blockAuthor();
                            if (v == 'delete') _deleteNote();
                          },
                          itemBuilder: (_) => [
                            if (canShare(m)) PopupMenuItem(value: 'share', child: Text(t.noteShare)),
                            if (!isOwn) PopupMenuItem(value: 'report', child: Text(t.noteReport)),
                            if (!isOwn) PopupMenuItem(value: 'block', child: Text(t.noteBlockUser(m.username))),
                            if (isOwn)
                              PopupMenuItem(
                                value: 'delete',
                                child: Text(t.commonDelete, style: const TextStyle(color: GeoNoteTheme.error)),
                              ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    if (locked)
                      _LockedBox(
                        radius: m.mysteryRadius,
                        teaser: m.teaser,
                        unlocking: _unlocking,
                        onUnlock: _unlockMystery,
                      )
                    else
                      Text(
                        _unlockedContent ?? messagePreview(t, m),
                        style: TextStyle(
                          fontSize: 20,
                          height: 28 / 20,
                          color: m.isCapsulePending ? GeoNoteTheme.textSecondary : GeoNoteTheme.text,
                        ),
                      ),
                    if (m.hashtags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        children: m.hashtags
                            .map((t) => Text('#$t',
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w500, color: GeoNoteTheme.accentText)))
                            .toList(),
                      ),
                    ],
                    if (_notice != null) ...[
                      const SizedBox(height: 12),
                      Semantics(
                        liveRegion: true,
                        child: Text(_notice!, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.error)),
                      ),
                    ],
                    const SizedBox(height: 20),
                    _ReactionsBar(emojis: _emojis, reactions: _reactions, onToggle: _toggleReaction),
                    const SizedBox(height: 24),
                    Text(
                      _comments.isEmpty ? t.noteComments : t.noteCommentsCount(_comments.length),
                      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: GeoNoteTheme.text),
                    ),
                    const SizedBox(height: 8),
                    if (_loadingComments)
                      const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(
                            child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
                      )
                    else if (_commentsError)
                      Row(
                        children: [
                          Expanded(
                            child: Text(t.noteCommentsUnavailable,
                                style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
                          ),
                          TextButton(onPressed: _loadComments, child: Text(t.commonRetry)),
                        ],
                      )
                    else if (_comments.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Text(t.noteNoComments,
                            style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
                      )
                    else
                      ..._comments.map((c) => _CommentTile(
                            comment: c,
                            canDelete: auth.user != null && c['user_id'] == auth.user!.id,
                            onDelete: () => _deleteComment(c['id'] as String),
                            onBlock: auth.user != null && c['user_id'] != auth.user!.id
                                ? () => _blockCommenter(c)
                                : null,
                          )),
                  ],
                ),
              ),
            ),
            const Divider(),
            if (auth.isLoggedIn)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _commentController,
                        maxLength: 300,
                        buildCounter: (_, {required currentLength, required isFocused, maxLength}) => null,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _addComment(),
                        decoration: InputDecoration(
                          hintText: t.noteCommentHint,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border:
                              OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                          enabledBorder:
                              OutlineInputBorder(borderRadius: BorderRadius.circular(22), borderSide: BorderSide.none),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(22),
                            borderSide: const BorderSide(color: GeoNoteTheme.accentText),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    _sendingComment
                        ? const SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                                child:
                                    SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
                          )
                        : IconButton(
                            tooltip: t.noteCommentSend,
                            onPressed: _addComment,
                            icon: const Icon(Icons.arrow_upward_rounded),
                            style: IconButton.styleFrom(
                              backgroundColor: GeoNoteTheme.accentText,
                              foregroundColor: Colors.white,
                              minimumSize: const Size(44, 44),
                            ),
                          ),
                  ],
                ),
              )
            else
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextButton(
                  onPressed: () => showSignInSheet(context, reason: SignInReason.comment),
                  child: Text(t.signInTitleComment),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LockedBox extends StatelessWidget {
  final int radius;
  final String teaser;
  final bool unlocking;
  final VoidCallback onUnlock;

  const _LockedBox({required this.radius, this.teaser = '', required this.unlocking, required this.onUnlock});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: GeoNoteTheme.background, borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          const Icon(Icons.lock_outline, size: 30, color: GeoNoteTheme.accent),
          const SizedBox(height: 10),
          Text(t.noteMysteryTitle,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600, color: GeoNoteTheme.text)),
          if (teaser.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              teaser,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  fontSize: 16, height: 22 / 16, fontStyle: FontStyle.italic, color: GeoNoteTheme.text),
            ),
          ],
          const SizedBox(height: 4),
          Text(
            t.noteMysteryHowTo(radius),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: unlocking ? null : onUnlock,
            style: FilledButton.styleFrom(minimumSize: const Size(0, 48), shape: const StadiumBorder()),
            icon: unlocking
                ? const SizedBox(
                    width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.lock_open_rounded, size: 18),
            label: Text(t.noteMysteryOpen),
          ),
        ],
      ),
    );
  }
}

class _ReactionsBar extends StatelessWidget {
  final List<String> emojis;
  final List<ReactionSummary> reactions;
  final void Function(String emoji) onToggle;

  const _ReactionsBar({required this.emojis, required this.reactions, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: emojis.map((emoji) {
        final i = reactions.indexWhere((r) => r.emoji == emoji);
        final count = i >= 0 ? reactions[i].count : 0;
        final reacted = i >= 0 && reactions[i].reacted;
        return Semantics(
          button: true,
          selected: reacted,
          label: t.noteReact(emoji, count),
          excludeSemantics: true,
          child: Material(
            color: reacted ? GeoNoteTheme.accentSoft : GeoNoteTheme.background,
            shape: StadiumBorder(
              side: BorderSide(color: reacted ? GeoNoteTheme.accent : Colors.transparent),
            ),
            child: InkWell(
              customBorder: const StadiumBorder(),
              onTap: () => onToggle(emoji),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44, minWidth: 52),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(emoji, style: const TextStyle(fontSize: 20)),
                      if (count > 0) ...[
                        const SizedBox(width: 6),
                        Text(
                          '$count',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: reacted ? GeoNoteTheme.accentText : GeoNoteTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CommentTile extends StatelessWidget {
  final Map<String, dynamic> comment;
  final bool canDelete;
  final VoidCallback onDelete;

  /// Bloquer l'auteur du commentaire (connecte, commentaire d'un autre).
  final VoidCallback? onBlock;

  const _CommentTile({required this.comment, required this.canDelete, required this.onDelete, this.onBlock});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final username = comment['username'] as String? ?? '?';
    final content = comment['content'] as String? ?? '';
    final createdAt = DateTime.tryParse(comment['created_at'] as String? ?? '');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GnAvatar(name: username, size: 32),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: username,
                      style: const TextStyle(fontWeight: FontWeight.w600, color: GeoNoteTheme.text),
                    ),
                    if (createdAt != null)
                      TextSpan(
                        text: '  ${timeAgo(t, createdAt)}',
                        style: const TextStyle(color: GeoNoteTheme.textSecondary, fontSize: 13),
                      ),
                  ]),
                  style: const TextStyle(fontSize: 14),
                ),
                const SizedBox(height: 2),
                Text(content, style: const TextStyle(fontSize: 15, height: 1.35, color: GeoNoteTheme.text)),
              ],
            ),
          ),
          if (canDelete)
            IconButton(
              tooltip: t.noteCommentDelete,
              onPressed: onDelete,
              icon: const Icon(Icons.delete_outline, size: 20, color: GeoNoteTheme.textSecondary),
            )
          else if (onBlock != null)
            PopupMenuButton<String>(
              tooltip: t.noteCommentOptions,
              icon: const Icon(Icons.more_horiz, size: 20, color: GeoNoteTheme.textSecondary),
              onSelected: (v) {
                if (v == 'block') onBlock!();
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'block', child: Text(t.noteBlockUser(username))),
              ],
            ),
        ],
      ),
    );
  }
}
