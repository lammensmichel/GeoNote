import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster/flutter_map_marker_cluster.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../models/message.dart';
import '../providers/auth_provider.dart';
import '../providers/events_provider.dart';
import '../providers/messages_provider.dart';
import '../services/api_service.dart';
import '../services/location_consent.dart';
import '../services/location_service.dart';
import '../services/share_link.dart';
import '../services/zone_watcher.dart';
import '../widgets/auth_buttons.dart';
import '../widgets/create_sheet.dart';
import '../widgets/message_popup.dart';
import '../widgets/nearby_banner.dart';
import '../widgets/note_gone_dialog.dart';
import '../widgets/search_bar_widget.dart';
import '../widgets/ui.dart';

/// Onglet Carte (maquette « 2. Carte »).
class MapScreen extends StatefulWidget {
  /// Vrai quand l'onglet Carte est affiche : on ne verifie les changements
  /// que dans ce cas (economise la batterie et le quota Redis).
  final bool active;

  const MapScreen({super.key, this.active = true});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with WidgetsBindingObserver {
  final MapController _mapController = MapController();
  final ApiService _api = ApiService();
  LatLng _center = LocationService.defaultLocation;
  LatLng _lastLoadCenter = LocationService.defaultLocation;
  LatLng? _myLocation;
  late final ZoneWatcher _zoneWatcher = ZoneWatcher(
    fetchVersion: (c) => _api.getZoneVersion(c.latitude, c.longitude, radius: 1000),
    onChanged: () {
      if (mounted) _forceLoadMessages();
    },
  );
  Timer? _debounce;
  DateTime _lastLoad = DateTime.fromMillisecondsSinceEpoch(0);

  /// Premier chargement pas encore fait : s'il n'y a rien tout pres, on
  /// dezoome une fois jusqu'aux notes trouvees plus loin.
  bool _firstLoad = true;
  bool _showHeatmap = false;
  List<Map<String, dynamic>> _heatmapPoints = [];

  /// Note choisie sur la carte (fiche en bas).
  Message? _selected;
  bool? _selectedLiked;
  int? _selectedLikes;
  bool _liking = false;

  /// Filtre par sujet (choisi dans la recherche).
  String? _hashtag;

  /// L'appli web a ete ouverte par un lien de note (`/n/<id>`) : la carte
  /// reste sur cette note au lieu de suivre ma position.
  bool _followShared = false;

  static const double _minReloadDistanceMeters = 100;
  static const Duration _minReloadInterval = Duration(seconds: 5);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final shared = takePendingSharedNote();
    if (shared != null) {
      _followShared = true;
      _openSharedNote(shared);
    }
    _initLocation();
    if (widget.active) _zoneWatcher.start();
  }

  @override
  void didUpdateWidget(MapScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active == oldWidget.active) return;
    if (widget.active) {
      _forceLoadMessages();
      _zoneWatcher.start();
    } else {
      _zoneWatcher.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _zoneWatcher.stop();
    _debounce?.cancel();
    super.dispose();
  }

  /// Pas de verification en arriere-plan : economise la batterie et le serveur.
  /// Au retour, on recharge tout de suite (des messages ont pu arriver).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (!widget.active || _zoneWatcher.isRunning) return;
      _forceLoadMessages();
      _zoneWatcher.start();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _zoneWatcher.stop();
    }
  }

  /// [recenter] : bouton « Ma position », qui recentre toujours, meme
  /// quand la carte a ete ouverte sur une note partagee.
  Future<void> _initLocation({bool recenter = false}) async {
    LatLng? location;
    try {
      // Sous la fiche d'une note partagee, pas de volet « Votre position » :
      // il reviendra avec « Ma position ».
      location = await LocationService.getCurrentLocation(
        userAction: recenter,
        prompt: recenter || !_followShared,
      );
    } catch (_) {
      location = null;
    }
    if (!mounted) return;
    // Ouverte par un lien : ma position (souvent connue apres la note)
    // ne deplace pas la carte.
    final stayOnShared = _followShared && !recenter;
    if (recenter) _followShared = false;
    if (location != null && stayOnShared) {
      setState(() => _myLocation = location);
    } else if (location != null) {
      setState(() {
        _center = location!;
        _myLocation = location;
      });
      _mapController.move(location, 15);
    } else if (_myLocation == null && !stayOnShared && (recenter || !LocationConsent.declined)) {
      showToast(context, AppLocalizations.of(context).mapLocationUnavailable);
    }
    final first = _firstLoad;
    _firstLoad = false;
    final center = _center;
    await _forceLoadMessages();
    // Seulement si la personne n'a pas bouge la carte entre-temps.
    if (!mounted || !first || _center != center || stayOnShared) return;
    if (context.read<MessagesProvider>().map.nobodyHere) _showAllNotes();
  }

  /// Lien partage (#66) : centre la carte sur la note et affiche sa fiche,
  /// sans compte. Note introuvable : « Cette note a disparu », et la carte
  /// revient a ma position.
  Future<void> _openSharedNote(String id) async {
    Message? note;
    try {
      note = await _api.getMessage(id);
    } catch (_) {
      if (!mounted) return;
      _backToMyLocation();
      showToast(context, AppLocalizations.of(context).mapSharedNoteFailed);
      return;
    }
    if (!mounted) return;
    if (note == null) {
      _backToMyLocation();
      await showNoteGoneDialog(context);
      return;
    }
    final position = LatLng(note.latitude, note.longitude);
    setState(() => _center = position);
    _select(note);
    _mapController.move(position, 16);
    _forceLoadMessages();
  }

  /// Lien partage sans note a montrer : la carte revient a ma position si
  /// elle est deja connue (sinon _initLocation s'en charge).
  void _backToMyLocation() {
    _followShared = false;
    final me = _myLocation;
    if (me == null) return;
    setState(() => _center = me);
    _mapController.move(me, 15);
    _forceLoadMessages();
  }

  /// Dezoome pour montrer toutes les notes d'une recherche elargie.
  void _showAllNotes() {
    final notes = context.read<MessagesProvider>().map;
    final center = notes.center;
    if (center == null || notes.error != null || !notes.isSparse || notes.messages.isEmpty) return;
    final farthest = notes.messages.map((m) => m.distanceMeters ?? 0.0).reduce(math.max);
    if (farthest <= 0) return;
    // Marge pour les bulles et les barres.
    final halfSize = math.max(MediaQuery.of(context).size.shortestSide / 2 - 48, 48.0);
    final zoom = zoomForDistance(farthest, center.latitude, halfSize);
    _mapController.move(center, math.min(zoom, _mapController.camera.zoom));
  }

  /// Ecrire depuis le bandeau : « ici » est le centre de la carte, ou ma
  /// position si la carte est centree dessus.
  void _writeHere() {
    final me = _myLocation;
    final atMyPlace = me != null && _distanceMeters(me, _center) < _minReloadDistanceMeters;
    openComposer(context, position: atMyPlace ? null : _center, onCreated: _forceLoadMessages);
  }

  /// Always load, ignoring debounce/distance checks.
  Future<void> _forceLoadMessages() {
    _lastLoadCenter = _center;
    _lastLoad = DateTime.now();
    _zoneWatcher.setCenter(_center);
    context.read<EventsProvider>().loadNearby(_center, radius: 5000);
    if (_showHeatmap) _loadHeatmap();
    return context.read<MessagesProvider>().map.load(_center);
  }

  Future<void> _loadHeatmap() async {
    try {
      final points = await _api.getHeatmap(_center.latitude, _center.longitude, radius: 2000);
      if (mounted) setState(() => _heatmapPoints = points);
    } catch (_) {}
  }

  void _toggleHeatmap() {
    setState(() => _showHeatmap = !_showHeatmap);
    if (_showHeatmap) _loadHeatmap();
    final t = AppLocalizations.of(context);
    showToast(context, _showHeatmap ? t.mapActivityShown : t.mapActivityHidden);
  }

  /// Smart reload: only if moved > 100m AND at least 5s since last load.
  void _onMapMoved() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 500), () {
      final dist = _distanceMeters(_center, _lastLoadCenter);
      final elapsed = DateTime.now().difference(_lastLoad);
      if (dist >= _minReloadDistanceMeters && elapsed >= _minReloadInterval) {
        _forceLoadMessages();
      }
    });
  }

  double _distanceMeters(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = _rad(b.latitude - a.latitude);
    final dLng = _rad(b.longitude - a.longitude);
    final x = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.sin(dLng / 2) * math.sin(dLng / 2);
    return r * 2 * math.atan2(math.sqrt(x), math.sqrt(1 - x));
  }

  double _rad(double deg) => deg * math.pi / 180;

  void _select(Message m) {
    setState(() {
      _selected = m;
      _selectedLiked = null;
      _selectedLikes = m.likesCount;
    });
  }

  void _openSelected() {
    final m = _selected;
    if (m != null) showMessageSheet(context, m, onRefresh: _forceLoadMessages);
  }

  Future<void> _likeSelected() async {
    final m = _selected;
    if (m == null || _liking) return;
    if (!context.read<AuthProvider>().isLoggedIn) {
      showSignInSheet(context, reason: SignInReason.like);
      return;
    }
    final failed = AppLocalizations.of(context).mapLikeFailed;
    setState(() => _liking = true);
    try {
      final data = await context.read<MessagesProvider>().toggleLikeAndReturn(m.id);
      if (!mounted || _selected?.id != m.id) return;
      setState(() {
        _selectedLiked = data['liked'] as bool?;
        final count = data['likes_count'];
        if (count is int) {
          _selectedLikes = count;
        } else if (_selectedLiked != null) {
          _selectedLikes = (_selectedLikes ?? 0) + (_selectedLiked! ? 1 : -1);
        }
      });
    } catch (_) {
      if (mounted) showToast(context, failed);
    } finally {
      if (mounted) setState(() => _liking = false);
    }
  }

  void _showEventSheet(GeoEvent event) {
    final t = AppLocalizations.of(context);
    showGnSheet<void>(
      context,
      builder: (_) => SheetContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(color: GeoNoteTheme.accentSoft, shape: BoxShape.circle),
                  child: const Icon(Icons.local_fire_department_outlined, color: GeoNoteTheme.accent),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.mapEventTitle,
                          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
                      Text(
                        eventLastNote(t, event.lastMessageAt, DateTime.now()),
                        style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              t.mapEventSummary(t.activityPosts(event.messageCount), t.mapEventPeople(event.userCount)),
              style: const TextStyle(fontSize: 16, color: GeoNoteTheme.text),
            ),
            if (event.topHashtags.isNotEmpty) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 10,
                children: event.topHashtags
                    .map((tag) => Text('#$tag',
                        style:
                            const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: GeoNoteTheme.accentText)))
                    .toList(),
              ),
            ],
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  List<Message> _visible(List<Message> all) {
    if (_hashtag == null) return all;
    final tag = _hashtag!.toLowerCase();
    return all.where((m) => m.hashtags.any((h) => h.toLowerCase() == tag)).toList();
  }

  @override
  Widget build(BuildContext context) {
    final notes = context.watch<MessagesProvider>().map;
    final eventsProvider = context.watch<EventsProvider>();
    final messages = _visible(notes.messages);
    final topInset = MediaQuery.of(context).padding.top;
    final t = AppLocalizations.of(context);

    final markers = messages
        .map((msg) => Marker(
              point: LatLng(msg.latitude, msg.longitude),
              width: 200,
              height: 54,
              alignment: Alignment.topCenter,
              child: _NotePin(
                message: msg,
                selected: _selected?.id == msg.id,
                onTap: () => _select(msg),
              ),
            ))
        .toList();

    final eventMarkers = eventsProvider.events
        .map((event) => Marker(
              point: LatLng(event.lat, event.lng),
              width: 200,
              height: 54,
              alignment: Alignment.topCenter,
              child: _EventPin(event: event, onTap: () => _showEventSheet(event)),
            ))
        .toList();

    return Scaffold(
      backgroundColor: GeoNoteTheme.mapBackground,
      body: Stack(
        children: [
          FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _center,
              initialZoom: 13,
              minZoom: 3,
              maxZoom: 19,
              backgroundColor: GeoNoteTheme.mapBackground,
              interactionOptions: const InteractionOptions(flags: InteractiveFlag.all),
              onPositionChanged: (pos, _) {
                _center = pos.center ?? _center;
              },
              onMapEvent: (event) {
                if (event is MapEventMoveEnd) _onMapMoved();
              },
              onTap: (_, __) {
                if (_selected != null) setState(() => _selected = null);
              },
              onLongPress: (_, latlng) => openComposer(context, position: latlng, onCreated: _forceLoadMessages),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.geonote.app',
                maxZoom: 19,
              ),
              if (_showHeatmap && _heatmapPoints.isNotEmpty)
                CircleLayer(
                  circles: _heatmapPoints.map((p) {
                    final intensity = (p['intensity'] as num?)?.toInt() ?? 1;
                    final opacity = (intensity / 10).clamp(0.15, 0.5).toDouble();
                    final radius = (30 + intensity * 8).clamp(30, 120).toDouble();
                    return CircleMarker(
                      point: LatLng((p['lat'] as num).toDouble(), (p['lng'] as num).toDouble()),
                      radius: radius,
                      color: GeoNoteTheme.accent.withValues(alpha: opacity),
                      borderColor: GeoNoteTheme.accent.withValues(alpha: opacity * 0.5),
                      borderStrokeWidth: 1,
                    );
                  }).toList(),
                ),
              if (_myLocation != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _myLocation!,
                      width: 50,
                      height: 50,
                      child: const _MyLocationDot(),
                    ),
                  ],
                ),
              MarkerClusterLayerWidget(
                options: MarkerClusterLayerOptions(
                  maxClusterRadius: 60,
                  size: const Size(48, 48),
                  markers: [...markers, ...eventMarkers],
                  builder: (context, clusterMarkers) => Semantics(
                    label: t.mapCluster(t.activityPosts(clusterMarkers.length)),
                    button: true,
                    excludeSemantics: true,
                    child: Container(
                      decoration: const BoxDecoration(
                        color: GeoNoteTheme.surface,
                        shape: BoxShape.circle,
                        boxShadow: [BoxShadow(color: Color(0x24000000), blurRadius: 18, offset: Offset(0, 6))],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        '${clusterMarkers.length}',
                        style:
                            const TextStyle(color: GeoNoteTheme.accentText, fontWeight: FontWeight.w700, fontSize: 16),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // Barre de recherche + bouton de position.
          Positioned(
            top: topInset + 12,
            left: 16,
            right: 16,
            child: ContentWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: SearchBarWidget(
                          floating: true,
                          busy: notes.loading,
                          onHashtagSelected: (tag) => setState(() {
                            _hashtag = tag;
                            _selected = null;
                          }),
                          onUserSelected: (_, username) => showToast(context, t.mapUserProfile(username)),
                          onClear: () => setState(() => _hashtag = null),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        children: [
                          RoundIconButton(
                            icon: Icons.near_me_rounded,
                            tooltip: t.mapMyLocation,
                            iconColor: GeoNoteTheme.accent,
                            size: 48,
                            shadow: true,
                            onPressed: () => _initLocation(recenter: true),
                          ),
                          const SizedBox(height: 10),
                          RoundIconButton(
                            icon: _showHeatmap ? Icons.layers : Icons.layers_outlined,
                            tooltip: _showHeatmap ? t.mapHideActivity : t.mapShowActivity,
                            iconColor: _showHeatmap ? GeoNoteTheme.accent : GeoNoteTheme.text,
                            size: 48,
                            shadow: true,
                            onPressed: _toggleHeatmap,
                          ),
                        ],
                      ),
                    ],
                  ),
                  if (_hashtag != null || notes.error != null) const SizedBox(height: 10),
                  if (_hashtag != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _FilterChip(
                        label: '#$_hashtag',
                        onClear: () => setState(() => _hashtag = null),
                      ),
                    ),
                  if (notes.error != null && !notes.loading)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: _ErrorPill(onRetry: _forceLoadMessages),
                      ),
                    ),
                ],
              ),
            ),
          ),

          // Peu de notes ici : recherche elargie, invitation a ecrire.
          if (_selected == null && _hashtag == null && notes.error == null && notes.isSparse)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: GeoNoteTheme.maxContentWidth),
                  child: NearbyBanner(notes: notes, onWrite: _writeHere, onShowAll: _showAllNotes),
                ),
              ),
            ),

          // Fiche de la note choisie.
          if (_selected != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 24,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: GeoNoteTheme.maxContentWidth),
                  child: _SelectedNoteCard(
                    message: _selected!,
                    liked: _selectedLiked,
                    likes: _selectedLikes ?? _selected!.likesCount,
                    onLike: _likeSelected,
                    onOpen: _openSelected,
                    onClose: () => setState(() => _selected = null),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// « Dernière note il y a 12 min » d'un lieu anime (fiche « Ça bouge ici »).
String eventLastNote(AppLocalizations t, DateTime lastMessageAt, DateTime now) {
  final ago = now.difference(lastMessageAt);
  if (ago.inMinutes < 5) return t.mapEventNow;
  if (ago.inMinutes < 60) return t.mapEventMinutesAgo(ago.inMinutes);
  return t.mapEventHoursAgo(ago.inHours);
}

/// Bulle d'une note sur la carte : initiale + debut du texte.
class _NotePin extends StatelessWidget {
  final Message message;
  final bool selected;
  final VoidCallback onTap;

  const _NotePin({required this.message, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = message;
    final t = AppLocalizations.of(context);
    final text = m.isLocked
        ? t.noteMysteryTitle
        : m.isCapsulePending
            ? t.mapCapsulePin(capsuleCountdown(t, m))
            : m.content.replaceAll('\n', ' ');
    final pinLabel = t.mapPinSemantics(m.username, text);
    return _Bubble(
      // Note payee : le lecteur d'ecran l'annonce d'abord, et la bulle a l'icone de vitrine.
      semanticLabel: m.isSponsored ? '${sponsoredText(t, m)}. $pinLabel' : pinLabel,
      onTap: onTap,
      selected: selected,
      leading: m.isSponsored
          ? Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(color: GeoNoteTheme.textSecondary, shape: BoxShape.circle),
              child: const Icon(Icons.storefront_outlined, size: 15, color: Colors.white),
            )
          : m.isLocked || m.isCapsulePending
              ? Container(
                  width: 26,
                  height: 26,
                  decoration: const BoxDecoration(color: GeoNoteTheme.accentText, shape: BoxShape.circle),
                  child: Icon(m.isLocked ? Icons.lock_outline : Icons.schedule, size: 15, color: Colors.white),
                )
              : GnAvatar(name: m.username, size: 26),
      text: text,
    );
  }
}

class _EventPin extends StatelessWidget {
  final GeoEvent event;
  final VoidCallback onTap;

  const _EventPin({required this.event, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final notes = t.activityPosts(event.messageCount);
    final text = event.topHashtags.isNotEmpty
        ? '#${event.topHashtags.first} · ${event.messageCount}'
        : t.mapEventPin(notes);
    return _Bubble(
      semanticLabel: t.mapEventSemantics(notes),
      onTap: onTap,
      leading: Container(
        width: 26,
        height: 26,
        decoration: const BoxDecoration(color: GeoNoteTheme.accentSoft, shape: BoxShape.circle),
        child: const Icon(Icons.local_fire_department, size: 16, color: GeoNoteTheme.accent),
      ),
      text: text,
    );
  }
}

class _Bubble extends StatelessWidget {
  final Widget leading;
  final String text;
  final String semanticLabel;
  final VoidCallback onTap;
  final bool selected;

  const _Bubble({
    required this.leading,
    required this.text,
    required this.semanticLabel,
    required this.onTap,
    this.selected = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticLabel,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Container(
              constraints: const BoxConstraints(maxWidth: 190, minHeight: 42),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: GeoNoteTheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: selected ? Border.all(color: GeoNoteTheme.accent, width: 2) : null,
                boxShadow: const [BoxShadow(color: Color(0x24000000), blurRadius: 18, offset: Offset(0, 6))],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  leading,
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      text,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 14, fontWeight: FontWeight.w500, height: 18 / 14, color: GeoNoteTheme.text),
                    ),
                  ),
                ],
              ),
            ),
            Transform.translate(
              offset: const Offset(0, -6),
              child: Transform.rotate(
                angle: math.pi / 4,
                child: Container(width: 12, height: 12, color: GeoNoteTheme.surface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MyLocationDot extends StatelessWidget {
  const _MyLocationDot();

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: AppLocalizations.of(context).mapYouAreHere,
      image: true,
      child: Center(
        child: Container(
          width: 22,
          height: 22,
          decoration: BoxDecoration(
            color: GeoNoteTheme.locationBlue,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 4),
            boxShadow: const [BoxShadow(color: Color(0x290A84FF), spreadRadius: 14)],
          ),
        ),
      ),
    );
  }
}

class _SelectedNoteCard extends StatelessWidget {
  final Message message;
  final bool? liked;
  final int likes;
  final VoidCallback onLike;
  final VoidCallback onOpen;
  final VoidCallback onClose;

  const _SelectedNoteCard({
    required this.message,
    required this.liked,
    required this.likes,
    required this.onLike,
    required this.onOpen,
    required this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final m = message;
    final t = AppLocalizations.of(context);
    final likesText = t.profileNoteLikes(likes);
    return Dismissible(
      key: ValueKey(m.id),
      direction: DismissDirection.down,
      onDismissed: (_) => onClose(),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: GeoNoteTheme.cardShadow,
        ),
        child: Material(
          color: GeoNoteTheme.surface,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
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
                                style: const TextStyle(
                                    fontSize: 15, fontWeight: FontWeight.w600, color: GeoNoteTheme.text)),
                            Text(
                              messageMeta(t, m),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        button: true,
                        label: liked == true ? t.mapUnlikeSemantics(likesText) : t.mapLikeSemantics(likesText),
                        excludeSemantics: true,
                        child: Tooltip(
                          message: t.mapLike,
                          child: Material(
                            color: GeoNoteTheme.accentSoft,
                            shape: const CircleBorder(),
                            child: InkWell(
                              customBorder: const CircleBorder(),
                              onTap: onLike,
                              child: SizedBox(
                                width: 44,
                                height: 44,
                                child: Icon(
                                  liked == false ? Icons.favorite_border_rounded : Icons.favorite_rounded,
                                  size: 20,
                                  color: GeoNoteTheme.accent,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    messagePreview(t, m),
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 22 / 16,
                      color: m.isLocked || m.isCapsulePending ? GeoNoteTheme.textSecondary : GeoNoteTheme.text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    t.mapCardStats(likesText, t.noteCommentCount(m.commentsCount)),
                    style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final VoidCallback onClear;

  const _FilterChip({required this.label, required this.onClear});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GeoNoteTheme.text,
      shape: const StadiumBorder(),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onClear,
        child: Semantics(
          button: true,
          label: AppLocalizations.of(context).mapFilterSemantics(label),
          excludeSemantics: true,
          child: Container(
            height: 44,
            padding: const EdgeInsets.only(left: 16, right: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w600)),
                const SizedBox(width: 6),
                const Icon(Icons.close_rounded, size: 18, color: Colors.white),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ErrorPill extends StatelessWidget {
  final VoidCallback onRetry;
  const _ErrorPill({required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Material(
      color: GeoNoteTheme.surface,
      shape: const StadiumBorder(),
      elevation: 2,
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onRetry,
        child: SizedBox(
          height: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.cloud_off_rounded, size: 18, color: GeoNoteTheme.textSecondary),
                const SizedBox(width: 8),
                Text(t.mapNotesUnavailable, style: const TextStyle(fontSize: 14, color: GeoNoteTheme.text)),
                Text(t.commonRetry,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: GeoNoteTheme.accentText)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
