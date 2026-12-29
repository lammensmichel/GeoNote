import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
import '../providers/auth_provider.dart';
import '../providers/messages_provider.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import 'auth_buttons.dart';
import 'rules_sheet.dart';
import 'ui.dart';

/// Limite du serveur : 500 octets (UTF-8). On compte donc les octets pour ne
/// jamais laisser publier une note que l'API refuserait.
const int kMaxNoteBytes = 500;

/// Ouvre le volet « Nouvelle note », ou le volet de connexion en mode invite.
Future<void> openComposer(BuildContext context, {LatLng? position, VoidCallback? onCreated}) async {
  final auth = context.read<AuthProvider>();
  if (!auth.isLoggedIn) {
    await showSignInSheet(context, reason: SignInReason.publish);
    return;
  }
  // « Règles de GeoNote » acceptées une fois, avant la première note (#88).
  if (!await ensureRulesAccepted(context) || !context.mounted) return;
  final messages = context.read<MessagesProvider>();
  final where = position ?? LocationService.lastKnownOrDefault;
  await showCreateSheet(
    context,
    position: where,
    pickedOnMap: position != null,
    onCreated: () {
      (onCreated ?? messages.map.reload)();
      messages.around.reload();
    },
  );
}

/// Ouvre le volet « Nouvelle note » (maquette « 4. Écrire une note »).
Future<void> showCreateSheet(
  BuildContext context, {
  required LatLng position,
  required VoidCallback onCreated,
  bool pickedOnMap = false,
}) {
  return showGnSheet<void>(
    context,
    builder: (_) => CreateSheet(
      position: position,
      onCreated: onCreated,
      pickedOnMap: pickedOnMap,
    ),
  );
}

class CreateSheet extends StatefulWidget {
  final LatLng position;
  final VoidCallback onCreated;

  /// Vrai si le lieu vient d'un appui long sur la carte (sinon : ma position).
  final bool pickedOnMap;

  const CreateSheet({
    super.key,
    required this.position,
    required this.onCreated,
    this.pickedOnMap = false,
  });

  @override
  State<CreateSheet> createState() => _CreateSheetState();
}

/// « 50,8467, 4,3525 » (virgule decimale en francais et en neerlandais),
/// « 50.8467, 4.3525 » en anglais.
String coordsLabel(LatLng p, String localeName) {
  final text = '${p.latitude.toStringAsFixed(4)}, ${p.longitude.toStringAsFixed(4)}';
  return localeName.startsWith('en') ? text : text.replaceAll('.', ',');
}

/// Date d'ouverture d'une capsule : « le 24/12/2026 à 14:05 » (meme forme
/// jour/mois/annee et 24 h dans les 3 langues, comme en Belgique).
String capsuleOpeningLabel(AppLocalizations t, DateTime d) {
  String two(int n) => n.toString().padLeft(2, '0');
  return t.createOpensOn('${two(d.day)}/${two(d.month)}/${d.year}', '${two(d.hour)}:${two(d.minute)}');
}

class _CreateSheetState extends State<CreateSheet> {
  final _controller = TextEditingController();
  final _focus = FocusNode();
  String _visibility = 'public';
  String _messageType = 'standard';
  DateTime? _scheduledAt;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  int get _bytes => utf8.encode(_controller.text).length;
  bool get _hasText => _controller.text.trim().isNotEmpty;
  bool get _tooLong => _bytes > kMaxNoteBytes;
  bool get _canPublish => !_submitting && _hasText && !_tooLong && (_messageType != 'capsule' || _scheduledAt != null);

  Future<void> _pickDate() async {
    final t = AppLocalizations.of(context);
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _scheduledAt ?? now.add(const Duration(days: 1)),
      firstDate: now,
      lastDate: now.add(const Duration(days: 365)),
      // Annuler / OK : textes de Material, deja dans la langue de l'appli.
      helpText: t.createOpenDate,
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_scheduledAt ?? now),
      helpText: t.createOpenTime,
    );
    if (time == null || !mounted) return;
    setState(() {
      _scheduledAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  void _setType(String type) {
    setState(() => _messageType = type);
    if (type == 'capsule' && _scheduledAt == null) _pickDate();
  }

  /// « Sujet » : ajoute un # pour ecrire un hashtag.
  void _insertHashtag() {
    final text = _controller.text;
    final sel = _controller.selection;
    final at = sel.isValid ? sel.start : text.length;
    final needsSpace = at > 0 && text[at - 1] != ' ' && text[at - 1] != '\n';
    final insert = needsSpace ? ' #' : '#';
    final newText = text.replaceRange(at, sel.isValid ? sel.end : at, insert);
    _controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: at + insert.length),
    );
    _focus.requestFocus();
  }

  Future<void> _submit() async {
    if (!_canPublish) return;
    final t = AppLocalizations.of(context);
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await context.read<MessagesProvider>().create(
            content: _controller.text.trim(),
            latitude: widget.position.latitude,
            longitude: widget.position.longitude,
            visibility: _visibility,
            messageType: _messageType,
            scheduledAt: _messageType == 'capsule' ? _scheduledAt?.toUtc().toIso8601String() : null,
          );
      widget.onCreated();
      if (mounted) {
        final messenger = ScaffoldMessenger.maybeOf(context);
        Navigator.pop(context);
        messenger?.showSnackBar(SnackBar(content: Text(t.createPublished)));
      }
    } on ApiException catch (e) {
      // SPAM_LIMIT ici = delai entre deux notes (anti-spam du serveur).
      final text = e.code == 'SPAM_LIMIT' ? t.errorPostCooldown : apiErrorMessage(t, e);
      // Regles changees depuis la connexion : montrees au prochain essai.
      if (mounted && e.code == 'RULES_NOT_ACCEPTED') context.read<AuthProvider>().markRulesNotAccepted();
      if (mounted) setState(() => _error = text);
    } catch (_) {
      if (mounted) setState(() => _error = t.createFailedNetwork);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final media = MediaQuery.of(context);
    final coords = coordsLabel(widget.position, t.localeName);
    final title = switch (_messageType) {
      'mystery' => t.createTitleMystery,
      'capsule' => t.createTitleCapsule,
      _ => t.createTitleStandard,
    };
    final hint = switch (_messageType) {
      'mystery' => t.createHintMystery,
      'capsule' => t.createHintCapsule,
      _ => t.createHintStandard,
    };
    final help = switch (_messageType) {
      'mystery' => t.createHelpMystery,
      'capsule' => t.createHelpCapsule,
      _ => t.createHelpStandard,
    };
    final visibilityLabels = {
      'public': t.createVisibilityPublic,
      'friends': t.createVisibilityFriends,
      'private': t.createVisibilityPrivate,
    };
    final typeLabels = {
      'standard': t.createTypeStandard,
      'mystery': t.createTypeMystery,
      'capsule': t.createTypeCapsule,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final gap = media.padding.top > 0 ? 8.0 : 54.0;
        final height = (constraints.maxHeight - gap).clamp(320.0, 900.0);
        return Container(
          height: height,
          decoration: const BoxDecoration(
            color: GeoNoteTheme.surface,
            borderRadius: BorderRadius.vertical(top: Radius.circular(GeoNoteTheme.radiusSheet)),
            boxShadow: [BoxShadow(color: Color(0x1A000000), blurRadius: 24, offset: Offset(0, -6))],
          ),
          padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SheetHandle(),
                SizedBox(
                  height: 52,
                  child: Row(
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          foregroundColor: GeoNoteTheme.textMuted,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w400),
                        ),
                        child: Text(t.commonCancel),
                      ),
                      Expanded(
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: GeoNoteTheme.text,
                            ),
                          ),
                        ),
                      ),
                      FilledButton(
                        onPressed: _canPublish ? _submit : null,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 36),
                          padding: const EdgeInsets.symmetric(horizontal: 18),
                          shape: const StadiumBorder(),
                          disabledBackgroundColor: GeoNoteTheme.separator,
                          disabledForegroundColor: GeoNoteTheme.textSecondary,
                          textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                        ),
                        child: _submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(t.createPublish),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 12),
                        Semantics(
                          label: t.createNoteLabel,
                          child: TextField(
                            controller: _controller,
                            focusNode: _focus,
                            autofocus: true,
                            minLines: 5,
                            maxLines: 10,
                            keyboardType: TextInputType.multiline,
                            textCapitalization: TextCapitalization.sentences,
                            style: const TextStyle(fontSize: 22, height: 30 / 22, color: GeoNoteTheme.text),
                            decoration: InputDecoration(
                              hintText: hint,
                              hintStyle:
                                  const TextStyle(fontSize: 22, height: 30 / 22, color: GeoNoteTheme.textTertiary),
                              filled: false,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.centerRight,
                          child: Text(
                            '$_bytes / $kMaxNoteBytes',
                            semanticsLabel: t.createLengthSemantics(_bytes, kMaxNoteBytes),
                            style: TextStyle(
                              fontSize: 13,
                              color: _tooLong ? GeoNoteTheme.error : GeoNoteTheme.textTertiary,
                            ),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          decoration: BoxDecoration(
                            color: GeoNoteTheme.background,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Column(
                            children: [
                              _Row(
                                icon: Icons.location_on_outlined,
                                iconColor: GeoNoteTheme.accent,
                                title: t.createHere,
                                subtitle: widget.pickedOnMap ? t.createPickedOnMap(coords) : t.createMyPosition(coords),
                              ),
                              const _Separator(),
                              _ChoiceRow(
                                icon: Icons.public,
                                title: t.createWhoCanSee,
                                value: _visibility,
                                labels: visibilityLabels,
                                onSelected: (v) => setState(() => _visibility = v),
                              ),
                              const _Separator(),
                              _ChoiceRow(
                                icon: Icons.auto_awesome_outlined,
                                title: t.createNoteType,
                                value: _messageType,
                                labels: typeLabels,
                                onSelected: _setType,
                              ),
                              if (_messageType == 'capsule') ...[
                                const _Separator(),
                                _Row(
                                  icon: Icons.event_outlined,
                                  title: t.createOpening,
                                  trailing: _scheduledAt != null ? capsuleOpeningLabel(t, _scheduledAt!) : t.createChoose,
                                  onTap: _pickDate,
                                ),
                              ],
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                          child: Text(
                            help,
                            style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            OutlinedButton.icon(
                              onPressed: _insertHashtag,
                              icon: const Icon(Icons.tag, size: 18),
                              label: Text(t.createTopic),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 44),
                                padding: const EdgeInsets.symmetric(horizontal: 16),
                                foregroundColor: GeoNoteTheme.text,
                                side: const BorderSide(color: GeoNoteTheme.border),
                                shape: const StadiumBorder(),
                                textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500),
                              ),
                            ),
                          ],
                        ),
                        if (_error != null) ...[
                          const SizedBox(height: 16),
                          Semantics(
                            liveRegion: true,
                            child: Text(_error!, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.error)),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Separator extends StatelessWidget {
  const _Separator();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, thickness: 1, indent: 50, color: GeoNoteTheme.separator);
}

class _Row extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String? subtitle;
  final String? trailing;
  final VoidCallback? onTap;

  const _Row({
    required this.icon,
    required this.title,
    this.iconColor = GeoNoteTheme.text,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: iconColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: GeoNoteTheme.text)),
                    if (subtitle != null)
                      Text(subtitle!, style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary)),
                  ],
                ),
              ),
              if (trailing != null)
                Flexible(
                  child: Text(
                    trailing!,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 16, color: GeoNoteTheme.textSecondary),
                  ),
                ),
              if (onTap != null) ...[
                const SizedBox(width: 4),
                const Icon(Icons.chevron_right, size: 20, color: GeoNoteTheme.chevron),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String value;
  final Map<String, String> labels;
  final ValueChanged<String> onSelected;

  const _ChoiceRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.labels,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<String>(
      tooltip: title,
      initialValue: value,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      itemBuilder: (_) => labels.entries
          .map((e) => CheckedPopupMenuItem<String>(
                value: e.key,
                checked: e.key == value,
                child: Text(e.value),
              ))
          .toList(),
      child: IgnorePointer(
        child: _Row(
          icon: icon,
          title: title,
          trailing: labels[value],
          onTap: () {},
        ),
      ),
    );
  }
}
