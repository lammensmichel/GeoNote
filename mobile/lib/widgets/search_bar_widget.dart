import 'dart:async';

import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../models/message.dart';
import '../services/api_service.dart';

/// Barre de recherche en pilule (sujets #hashtag ou personnes), avec la
/// liste des resultats en dessous.
class SearchBarWidget extends StatefulWidget {
  final void Function(String hashtag)? onHashtagSelected;
  final void Function(String userId, String username)? onUserSelected;
  final VoidCallback? onClear;

  /// Ombre portee (sur la carte).
  final bool floating;
  final bool autofocus;

  /// Indicateur de chargement a droite (ex. notes de la carte).
  final bool busy;

  const SearchBarWidget({
    super.key,
    this.onHashtagSelected,
    this.onUserSelected,
    this.onClear,
    this.floating = false,
    this.autofocus = false,
    this.busy = false,
  });

  @override
  State<SearchBarWidget> createState() => _SearchBarWidgetState();
}

class _SearchBarWidgetState extends State<SearchBarWidget> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _api = ApiService();

  Timer? _debounce;
  bool _isSearching = false;
  bool _searchFailed = false;
  bool _showResults = false;
  String _searchType = 'hashtag';

  List<Message> _messageResults = [];
  List<Map<String, dynamic>> _userResults = [];
  List<Map<String, dynamic>> _popularHashtags = [];
  int _totalResults = 0;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_onFocusChange);
    _loadPopularHashtags();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.removeListener(_onFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _onFocusChange() {
    if (_focusNode.hasFocus) setState(() => _showResults = true);
  }

  Future<void> _loadPopularHashtags() async {
    try {
      final hashtags = await _api.getPopularHashtags(limit: 10);
      if (mounted) setState(() => _popularHashtags = hashtags);
    } catch (_) {
      // Facultatif : sans sujets populaires, la liste reste vide.
    }
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    if (query.trim().isEmpty) {
      setState(() {
        _messageResults = [];
        _userResults = [];
        _totalResults = 0;
        _isSearching = false;
        _searchFailed = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
      _searchFailed = false;
    });

    _debounce = Timer(const Duration(milliseconds: 300), () async {
      if (!mounted) return;
      try {
        final q = _searchType == 'hashtag' ? query.replaceAll('#', '') : query.replaceAll('@', '');
        final result = await _api.search(q, type: _searchType).timeout(const Duration(seconds: 15));
        if (!mounted) return;
        setState(() {
          _isSearching = false;
          _totalResults = result['total'] as int? ?? 0;
          if (_searchType == 'hashtag') {
            final messages = result['messages'] as List<dynamic>? ?? [];
            _messageResults = messages.map((e) => Message.fromJson(e as Map<String, dynamic>)).toList();
            _userResults = [];
          } else {
            final users = result['users'] as List<dynamic>? ?? [];
            _userResults = users.cast<Map<String, dynamic>>();
            _messageResults = [];
          }
        });
      } catch (_) {
        if (mounted) {
          setState(() {
            _isSearching = false;
            _searchFailed = true;
          });
        }
      }
    });
  }

  void _close() {
    _controller.clear();
    _focusNode.unfocus();
    setState(() {
      _showResults = false;
      _messageResults = [];
      _userResults = [];
      _totalResults = 0;
    });
  }

  void _selectHashtag(String tag) {
    final cleaned = tag.replaceAll('#', '').trim();
    _close();
    if (cleaned.isNotEmpty) widget.onHashtagSelected?.call(cleaned);
  }

  void _selectUser(String userId, String username) {
    _close();
    widget.onUserSelected?.call(userId, username);
  }

  void _clearSearch() {
    _close();
    widget.onClear?.call();
  }

  void _toggleType() {
    setState(() {
      _searchType = _searchType == 'hashtag' ? 'user' : 'hashtag';
      _messageResults = [];
      _userResults = [];
      _totalResults = 0;
    });
    if (_controller.text.isNotEmpty) _onSearchChanged(_controller.text);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          height: 48,
          decoration: BoxDecoration(
            color: GeoNoteTheme.surface,
            borderRadius: BorderRadius.circular(24),
            boxShadow: widget.floating ? GeoNoteTheme.floatingShadow : null,
          ),
          padding: const EdgeInsets.only(left: 18, right: 4),
          child: Row(
            children: [
              const Icon(Icons.search_rounded, size: 20, color: GeoNoteTheme.textSecondary),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: _controller,
                  focusNode: _focusNode,
                  autofocus: widget.autofocus,
                  onChanged: _onSearchChanged,
                  onSubmitted: (v) {
                    if (_searchType == 'hashtag' && v.trim().isNotEmpty) _selectHashtag(v);
                  },
                  textInputAction: TextInputAction.search,
                  style: const TextStyle(fontSize: 16, color: GeoNoteTheme.text),
                  decoration: InputDecoration(
                    hintText: _searchType == 'hashtag' ? 'Rechercher un sujet' : 'Rechercher une personne',
                    hintStyle: const TextStyle(fontSize: 16, color: GeoNoteTheme.textSecondary),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    isDense: true,
                  ),
                ),
              ),
              if (widget.busy && !_showResults)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              if (_showResults || _controller.text.isNotEmpty) ...[
                IconButton(
                  tooltip: _searchType == 'hashtag' ? 'Chercher une personne' : 'Chercher un sujet',
                  onPressed: _toggleType,
                  icon: Icon(
                    _searchType == 'hashtag' ? Icons.person_search_outlined : Icons.tag,
                    size: 20,
                    color: GeoNoteTheme.accentText,
                  ),
                ),
                IconButton(
                  tooltip: 'Fermer la recherche',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded, size: 20, color: GeoNoteTheme.textSecondary),
                ),
              ],
            ],
          ),
        ),
        if (_showResults) _buildResults(),
      ],
    );
  }

  Widget _buildResults() {
    final hasQuery = _controller.text.trim().isNotEmpty;
    final Widget content;
    if (!hasQuery) {
      content = _popularHashtags.isEmpty
          ? const _Hint(text: 'Tapez un sujet, par exemple concert ou marché.')
          : _list([
              const _SectionLabel('Sujets populaires'),
              ..._popularHashtags.map((h) {
                final tag = h['tag'] as String? ?? '';
                return _ResultTile(
                  icon: Icons.tag,
                  title: '#$tag',
                  trailing: '${h['count'] ?? 0}',
                  onTap: () => _selectHashtag(tag),
                );
              }),
            ]);
    } else if (_isSearching) {
      content = const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))),
      );
    } else if (_searchFailed) {
      content = _Hint(
          text: 'La recherche a échoué.', action: 'Réessayer', onAction: () => _onSearchChanged(_controller.text));
    } else if (_searchType == 'hashtag') {
      final tag = _controller.text.replaceAll('#', '').trim();
      content = _messageResults.isEmpty
          ? const _Hint(text: 'Aucune note sur ce sujet.')
          : _list([
              _SectionLabel('$_totalResults résultat${_totalResults > 1 ? 's' : ''}'),
              _ResultTile(icon: Icons.tag, title: '#$tag', trailing: 'Filtrer', onTap: () => _selectHashtag(tag)),
              ..._messageResults.take(5).map((msg) => _ResultTile(
                    icon: Icons.notes_rounded,
                    title: msg.content,
                    subtitle: msg.username,
                    onTap: () => _selectHashtag(tag),
                  )),
            ]);
    } else {
      content = _userResults.isEmpty
          ? const _Hint(text: 'Aucune personne trouvée.')
          : _list([
              _SectionLabel('$_totalResults personne${_totalResults > 1 ? 's' : ''}'),
              ..._userResults.map((u) {
                final id = u['id'] as String? ?? '';
                final username = u['username'] as String? ?? '';
                return _ResultTile(icon: Icons.person_outline, title: username, onTap: () => _selectUser(id, username));
              }),
            ]);
    }

    return Container(
      margin: const EdgeInsets.only(top: 8),
      constraints: const BoxConstraints(maxHeight: 320),
      decoration: BoxDecoration(
        color: GeoNoteTheme.surface,
        borderRadius: BorderRadius.circular(GeoNoteTheme.radiusCard),
        boxShadow: GeoNoteTheme.floatingShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(color: Colors.transparent, child: content),
    );
  }

  Widget _list(List<Widget> children) =>
      ListView(shrinkWrap: true, padding: const EdgeInsets.symmetric(vertical: 8), children: children);
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 4),
      child: Text(
        text.toUpperCase(),
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.4,
          color: GeoNoteTheme.textSecondary,
        ),
      ),
    );
  }
}

class _ResultTile extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback onTap;

  const _ResultTile({required this.icon, required this.title, required this.onTap, this.subtitle, this.trailing});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      minTileHeight: 48,
      leading: Icon(icon, size: 20, color: GeoNoteTheme.accent),
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15)),
      subtitle: subtitle == null
          ? null
          : Text(subtitle!, style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary)),
      trailing: trailing == null
          ? null
          : Text(trailing!, style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary)),
    );
  }
}

class _Hint extends StatelessWidget {
  final String text;
  final String? action;
  final VoidCallback? onAction;

  const _Hint({required this.text, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      child: Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary))),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}
