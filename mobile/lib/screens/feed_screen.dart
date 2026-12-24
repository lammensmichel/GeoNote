import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/message.dart';
import '../providers/auth_provider.dart';
import '../providers/messages_provider.dart';
import '../services/location_service.dart';
import '../widgets/auth_buttons.dart';
import '../widgets/create_sheet.dart';
import '../widgets/message_card.dart';
import '../widgets/nearby_banner.dart';
import '../widgets/message_popup.dart';
import '../widgets/block_actions.dart';
import '../widgets/report_dialog.dart';
import '../widgets/search_bar_widget.dart';
import '../widgets/ui.dart';

/// Onglet « Autour » (maquette « 3. Autour de moi »).
class FeedScreen extends StatefulWidget {
  /// Vrai quand l'onglet est affiche : on charge a chaque ouverture.
  final bool active;

  const FeedScreen({super.key, this.active = true});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  String _sort = 'distance';
  String? _filterHashtag;
  bool _searchOpen = false;
  final _scrollController = ScrollController();

  static Map<String, String> _sorts(AppLocalizations t) => {
        'distance': t.feedSortNearest,
        'recent': t.feedSortRecent,
        'popular': t.feedSortPopular,
      };

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(FeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final location = await LocationService.currentOrDefault();
    if (!mounted) return;
    await context.read<MessagesProvider>().around.load(location);
  }

  void _scrollTop() {
    if (_scrollController.hasClients) {
      _scrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    }
  }

  void _setHashtag(String? tag) {
    setState(() => _filterHashtag = tag);
    _scrollTop();
  }

  void _open(Message m) => showMessageSheet(context, m, onRefresh: _load);

  Future<void> _like(Message m) async {
    if (!context.read<AuthProvider>().isLoggedIn) {
      showSignInSheet(context, reason: SignInReason.like);
      return;
    }
    final failed = AppLocalizations.of(context).mapLikeFailed;
    try {
      await context.read<MessagesProvider>().toggleLike(m.id);
      await _load();
    } catch (_) {
      if (mounted) showToast(context, failed);
    }
  }

  void _report(Message m) {
    if (!context.read<AuthProvider>().isLoggedIn) {
      showSignInSheet(context, reason: SignInReason.report);
      return;
    }
    showReportDialog(context, m.id);
  }

  Future<void> _block(Message m) async {
    if (!context.read<AuthProvider>().isLoggedIn) {
      showSignInSheet(context, reason: SignInReason.block);
      return;
    }
    if (await blockUserWithConfirm(context, m.userId, m.username)) _load();
  }

  Future<void> _delete(Message m) async {
    if (await deleteNoteWithConfirm(context, m.id)) _load();
  }

  List<Message> _sorted(List<Message> msgs) {
    var list = List.of(msgs);
    if (_filterHashtag != null) {
      final tag = _filterHashtag!.toLowerCase();
      list = list.where((m) => m.hashtags.any((h) => h.toLowerCase() == tag)).toList();
    }
    switch (_sort) {
      case 'recent':
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case 'popular':
        list.sort((a, b) => b.likesCount.compareTo(a.likesCount));
      default:
        list.sort((a, b) => (a.distanceMeters ?? double.infinity).compareTo(b.distanceMeters ?? double.infinity));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final notes = context.watch<MessagesProvider>().around;
    final me = context.watch<AuthProvider>().user;
    final topInset = MediaQuery.of(context).padding.top;
    final items = _sorted(notes.messages);

    final Widget body;
    if (notes.error != null && notes.messages.isEmpty) {
      body = SliverToBoxAdapter(
        child: EmptyState(
          icon: Icons.cloud_off_rounded,
          title: t.feedLoadErrorTitle,
          message: t.feedLoadErrorMessage,
          actionLabel: t.commonRetry,
          onAction: _load,
        ),
      );
    } else if (!notes.loaded || (notes.loading && notes.messages.isEmpty)) {
      body = const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    } else if (items.isEmpty) {
      body = SliverToBoxAdapter(
        child: _filterHashtag != null
            ? EmptyState(
                icon: Icons.tag,
                title: t.feedEmptyTopicTitle(_filterHashtag!),
                message: t.feedEmptyTopicMessage,
                actionLabel: t.feedShowAllNotes,
                onAction: () => _setHashtag(null),
              )
            : EmptyState(
                icon: Icons.explore_outlined,
                title: t.nearbyBeFirst,
                message: t.nearbyNoneWithin(formatRadius(notes.radius)),
                actionLabel: t.navCompose,
                onAction: () => openComposer(context),
              ),
      );
    } else {
      body = SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            final m = items[i];
            final own = me != null && me.id == m.userId;
            return MessageCard(
              message: m,
              onTap: () => _open(m),
              onLike: () => _like(m),
              onHashtagTap: _setHashtag,
              onReport: own ? null : () => _report(m),
              onBlock: own ? null : () => _block(m),
              showDelete: own,
              onDelete: () => _delete(m),
            );
          },
        ),
      );
    }

    return Scaffold(
      backgroundColor: GeoNoteTheme.background,
      body: RefreshIndicator(
        color: GeoNoteTheme.accentText,
        onRefresh: _load,
        child: ContentWidth(
          child: CustomScrollView(
            controller: _scrollController,
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(20, topInset + 14, 20, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ScreenHeader(
                        overline: t.feedOverline,
                        title: t.feedTitle,
                        trailing: RoundIconButton(
                          icon: _searchOpen ? Icons.close_rounded : Icons.search_rounded,
                          tooltip: _searchOpen ? t.searchClose : t.searchOpen,
                          onPressed: () => setState(() => _searchOpen = !_searchOpen),
                        ),
                      ),
                      if (_searchOpen) ...[
                        const SizedBox(height: 14),
                        SearchBarWidget(
                          autofocus: true,
                          onHashtagSelected: (tag) {
                            setState(() => _searchOpen = false);
                            _setHashtag(tag);
                          },
                          onUserSelected: (_, username) => showToast(context, t.mapUserProfile(username)),
                          onClear: () => setState(() => _searchOpen = false),
                        ),
                      ],
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ..._sorts(t).entries.map((e) => Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _SortChip(
                                    label: e.value,
                                    selected: _sort == e.key,
                                    onTap: () {
                                      setState(() => _sort = e.key);
                                      _scrollTop();
                                    },
                                  ),
                                )),
                            if (_filterHashtag != null)
                              _SortChip(
                                label: '#$_filterHashtag',
                                selected: true,
                                trailingIcon: Icons.close_rounded,
                                semanticHint: t.feedRemoveFilter,
                                onTap: () => _setHashtag(null),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (notes.isSparse && items.isNotEmpty && _filterHashtag == null)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                    child: NearbyBanner(notes: notes, onWrite: () => openComposer(context)),
                  ),
                ),
              body,
            ],
          ),
        ),
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? trailingIcon;
  final String? semanticHint;

  const _SortChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.trailingIcon,
    this.semanticHint,
  });

  @override
  Widget build(BuildContext context) {
    final fg = selected ? Colors.white : GeoNoteTheme.text;
    return Semantics(
      button: true,
      selected: selected,
      hint: semanticHint,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: GeoNoteTheme.minTap,
          child: Center(
            child: Material(
              color: selected ? GeoNoteTheme.text : GeoNoteTheme.surface,
              shape: const StadiumBorder(),
              child: InkWell(
                customBorder: const StadiumBorder(),
                onTap: onTap,
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: fg)),
                      if (trailingIcon != null) ...[
                        const SizedBox(width: 4),
                        Icon(trailingIcon, size: 16, color: fg),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
