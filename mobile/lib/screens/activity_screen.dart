import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../widgets/ui.dart';

/// Charge le classement local (remplacable dans les tests).
typedef LeaderboardLoader = Future<List<Map<String, dynamic>>> Function();

Future<List<Map<String, dynamic>>> _defaultLoader() async {
  final location = await LocationService.currentOrDefault();
  return ApiService().getLeaderboard(location.latitude, location.longitude, radius: 5000);
}

/// Onglet « Activité » : les plus actifs pres de chez vous (ancien classement).
class ActivityScreen extends StatefulWidget {
  /// Vrai quand l'onglet est affiche : on charge a la premiere ouverture.
  final bool active;
  final LeaderboardLoader? loader;

  /// Au-dela, on affiche une erreur au lieu de tourner sans fin.
  final Duration timeout;

  const ActivityScreen({
    super.key,
    this.active = true,
    this.loader,
    this.timeout = const Duration(seconds: 15),
  });

  @override
  State<ActivityScreen> createState() => _ActivityScreenState();
}

enum _Status { idle, loading, ready, error }

class _ActivityScreenState extends State<ActivityScreen> {
  List<Map<String, dynamic>> _entries = [];
  _Status _status = _Status.idle;

  @override
  void initState() {
    super.initState();
    if (widget.active) _load();
  }

  @override
  void didUpdateWidget(ActivityScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active && _status != _Status.loading) _load();
  }

  Future<void> _load() async {
    setState(() => _status = _Status.loading);
    try {
      final entries = await (widget.loader ?? _defaultLoader)().timeout(widget.timeout);
      if (!mounted) return;
      setState(() {
        _entries = entries;
        _status = _Status.ready;
      });
    } catch (_) {
      if (mounted) setState(() => _status = _Status.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.of(context).padding.top;

    final Widget content = switch (_status) {
      _Status.idle || _Status.loading => const Padding(
          padding: EdgeInsets.all(48),
          child: Center(child: CircularProgressIndicator()),
        ),
      _Status.error => EmptyState(
          icon: Icons.cloud_off_rounded,
          title: "Impossible de charger l'activité",
          message: 'Vérifiez votre connexion et réessayez.',
          actionLabel: 'Réessayer',
          onAction: _load,
        ),
      _Status.ready when _entries.isEmpty => EmptyState(
          icon: Icons.notifications_none_rounded,
          title: "Pas encore d'activité près de chez vous",
          message: 'Les personnes qui laissent des notes dans le quartier apparaîtront ici.',
          actionLabel: 'Actualiser',
          onAction: _load,
        ),
      _Status.ready => _Leaderboard(entries: _entries),
    };

    return Scaffold(
      backgroundColor: GeoNoteTheme.background,
      body: RefreshIndicator(
        color: GeoNoteTheme.accentText,
        onRefresh: _load,
        child: ContentWidth(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, topInset + 14, 16, 24),
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: ScreenHeader(overline: '30 derniers jours', title: 'Activité'),
              ),
              const SizedBox(height: 24),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  'Les plus actifs près de chez vous',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text),
                ),
              ),
              const SizedBox(height: 10),
              content,
            ],
          ),
        ),
      ),
    );
  }
}

class _Leaderboard extends StatelessWidget {
  final List<Map<String, dynamic>> entries;
  const _Leaderboard({required this.entries});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          decoration: BoxDecoration(
            color: GeoNoteTheme.surface,
            borderRadius: BorderRadius.circular(GeoNoteTheme.radiusCard),
          ),
          child: Column(
            children: [
              for (var i = 0; i < entries.length; i++) ...[
                if (i > 0) const Divider(height: 1, indent: 64),
                _Row(rank: i + 1, entry: entries[i]),
              ],
            ],
          ),
        ),
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 12, 4, 0),
          child: Text(
            "Dans un rayon de 5 km. Score : 10 points par note publiée, 5 points par j'aime reçu.",
            style: TextStyle(fontSize: 13, height: 1.35, color: GeoNoteTheme.textSecondary),
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  final int rank;
  final Map<String, dynamic> entry;
  const _Row({required this.rank, required this.entry});

  @override
  Widget build(BuildContext context) {
    final username = entry['username'] as String? ?? '?';
    final posts = (entry['total_posts'] as num?)?.toInt() ?? 0;
    final likes = (entry['total_likes'] as num?)?.toInt() ?? 0;
    final score = (entry['score'] as num?)?.toInt() ?? 0;

    return Semantics(
      label: '$rank. $username, $posts notes, $likes j\'aime, $score points',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            SizedBox(
              width: 24,
              child: Text(
                '$rank',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: rank <= 3 ? GeoNoteTheme.accentText : GeoNoteTheme.textSecondary,
                ),
              ),
            ),
            GnAvatar(name: username),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    username,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GeoNoteTheme.text),
                  ),
                  Text(
                    "$posts note${posts > 1 ? 's' : ''} · $likes j'aime",
                    style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                  ),
                ],
              ),
            ),
            Text(
              '$score pts',
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: GeoNoteTheme.text),
            ),
          ],
        ),
      ),
    );
  }
}
