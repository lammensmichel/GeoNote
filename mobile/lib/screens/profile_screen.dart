import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../config/contact.dart';
import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../l10n/error_messages.dart';
import '../models/message.dart';
import '../providers/auth_provider.dart';
import '../services/api_service.dart';
import '../widgets/block_actions.dart';
import '../widgets/language_sheet.dart';
import '../services/external_sign_in.dart';
import '../widgets/auth_buttons.dart';
import '../widgets/message_popup.dart';
import '../widgets/rules_sheet.dart';
import '../widgets/ui.dart';
import 'legal_screen.dart';

/// Onglet « Moi » (maquette « 5. Profil »).
class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ApiService _api = ApiService();
  List<Message> _myMessages = [];
  Map<String, dynamic>? _profile;
  bool _loading = false;
  bool _error = false;
  String? _loadedFor;

  Future<void> _loadAll() async {
    final user = context.read<AuthProvider>().user;
    if (user == null) return;
    _loadedFor = user.id;
    setState(() {
      _loading = true;
      _error = false;
    });
    try {
      final results = await Future.wait([
        _api.getUserMessages(user.id),
        _api.getMyProfile(),
      ]).timeout(const Duration(seconds: 15));
      if (!mounted) return;
      setState(() {
        _myMessages = results[0] as List<Message>;
        _profile = results[1] as Map<String, dynamic>;
      });
    } catch (_) {
      if (mounted) setState(() => _error = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Map<String, dynamic>? get _streak => _profile?['streak'] as Map<String, dynamic>?;

  void _openSettings() {
    final auth = context.read<AuthProvider>();
    showGnSheet<void>(
      context,
      builder: (sheetContext) {
        final t = AppLocalizations.of(sheetContext);
        return SheetContainer(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(t.settingsTitle,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
              if (auth.user?.email != null) ...[
                const SizedBox(height: 4),
                Text(auth.user!.email!, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary)),
              ],
              const SizedBox(height: 16),
              _Group(children: [
                _GroupRow(
                  icon: Icons.emoji_events_outlined,
                  label: t.settingsBadges,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _openBadges();
                  },
                ),
                _GroupRow(
                  icon: Icons.language_rounded,
                  label: t.settingsLanguage,
                  value: currentLanguageName(sheetContext),
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showLanguageSheet(context);
                  },
                ),
                _GroupRow(
                  icon: Icons.description_outlined,
                  label: t.settingsLegal,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    openLegal(context);
                  },
                ),
                _GroupRow(
                  icon: Icons.gavel_rounded,
                  label: t.settingsRules,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showRulesSheet(context);
                  },
                ),
                _GroupRow(
                  icon: Icons.mail_outline_rounded,
                  label: t.settingsContact,
                  subtitle: kContactEmail,
                  onTap: () async {
                    // Pas d'appli de messagerie a ouvrir sur le web : on copie
                    // l'adresse (visible ici et dans les regles, exigence Apple).
                    final copied = t.contactCopied(kContactEmail);
                    Navigator.pop(sheetContext);
                    await Clipboard.setData(const ClipboardData(text: kContactEmail));
                    if (mounted) showToast(context, copied);
                  },
                ),
                _GroupRow(
                  icon: Icons.logout_rounded,
                  label: t.settingsLogout,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    auth.logout();
                  },
                ),
              ]),
              const SizedBox(height: 16),
              _Group(children: [
                _GroupRow(
                  icon: Icons.block_rounded,
                  label: t.settingsBlocked,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    showBlockedUsersSheet(context);
                  },
                ),
              ]),
              const SizedBox(height: 16),
              _Group(children: [
                _GroupRow(
                  icon: Icons.delete_outline_rounded,
                  label: t.settingsDeleteAccount,
                  destructive: true,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    _confirmDeleteAccount();
                  },
                ),
              ]),
            ],
          ),
        );
      },
    );
  }

  void _openBadges() {
    final streak = _streak;
    final badges = (_profile?['badges'] as List<dynamic>?) ?? [];
    final current = (streak?['current_streak'] as num?)?.toInt() ?? 0;
    final best = (streak?['max_streak'] as num?)?.toInt() ?? 0;
    final unlocks = (streak?['total_unlocks'] as num?)?.toInt() ?? 0;

    showGnSheet<void>(
      context,
      builder: (sheetContext) {
        final t = AppLocalizations.of(sheetContext);
        return SheetContainer(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SheetHandle(),
              const SizedBox(height: 16),
              Text(t.settingsBadges,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
              const SizedBox(height: 16),
              _Group(children: [
                _InfoRow(label: t.badgesCurrentStreak, value: t.badgesDays(current)),
                _InfoRow(label: t.badgesBestStreak, value: t.badgesDays(best)),
                _InfoRow(label: t.badgesMysteriesOpened, value: '$unlocks'),
              ]),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 8, 4, 0),
                child: Text(t.badgesStreakHint,
                    style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary)),
              ),
              const SizedBox(height: 20),
              Text(t.badgesCount(badges.length),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
              const SizedBox(height: 10),
              if (badges.isEmpty)
                Text(t.badgesEmpty, style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: badges
                      .map((b) => _BadgeChip(type: (b as Map<String, dynamic>)['badge_type'] as String? ?? ''))
                      .toList(),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
      },
    );
  }

  /// Suppression definitive du compte (RGPD) : confirmation par mot de
  /// passe, ou par une reconnexion Google pour un compte sans mot de passe.
  Future<void> _confirmDeleteAccount() async {
    final user = context.read<AuthProvider>().user;
    if (user != null && !user.hasPassword) return _confirmDeleteGoogleAccount();

    final controller = TextEditingController();
    String? error;
    bool busy = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final t = AppLocalizations.of(dialogContext);
          return AlertDialog(
          title: Text(t.deleteAccountTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.deleteAccountWarning),
              const SizedBox(height: 16),
              TextField(
                controller: controller,
                obscureText: true,
                autofocus: true,
                decoration: InputDecoration(labelText: t.deleteAccountPassword, errorText: error),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(dialogContext).pop(),
              style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
              child: Text(t.commonCancel),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
              onPressed: busy
                  ? null
                  : () async {
                      if (controller.text.isEmpty) {
                        setDialogState(() => error = t.deleteAccountPasswordRequired);
                        return;
                      }
                      setDialogState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await context.read<AuthProvider>().deleteAccount(controller.text);
                        if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                      } on ApiException catch (e) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          busy = false;
                          // Sans code (ancienne API), un 401 ici = mauvais mot de passe.
                          final wrongPassword = e.code == 'WRONG_PASSWORD' || (e.code == null && e.statusCode == 401);
                          error = wrongPassword ? t.deleteAccountWrongPassword : apiErrorMessage(t, e);
                        });
                      } catch (_) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          busy = false;
                          error = t.errorNetworkRetry;
                        });
                      }
                    },
              child: Text(t.commonDelete, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        );
        },
      ),
    );
    controller.dispose();
  }

  Future<void> _confirmDeleteGoogleAccount() async {
    String? error;
    bool busy = false;

    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final t = AppLocalizations.of(dialogContext);
          return AlertDialog(
          title: Text(t.deleteAccountTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(t.deleteAccountWarning),
              const SizedBox(height: 12),
              Text(
                t.deleteAccountGoogleHint,
                style: const TextStyle(color: GeoNoteTheme.textSecondary),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(error!, style: const TextStyle(color: GeoNoteTheme.error)),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: busy ? null : () => Navigator.of(dialogContext).pop(),
              style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.textMuted),
              child: Text(t.commonCancel),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: GeoNoteTheme.error),
              onPressed: busy
                  ? null
                  : () async {
                      setDialogState(() {
                        busy = true;
                        error = null;
                      });
                      try {
                        await context.read<AuthProvider>().deleteAccountWithGoogle();
                        if (dialogContext.mounted) Navigator.of(dialogContext).pop();
                        return;
                      } on ExternalSignInCancelled {
                        // Fenetre Google fermee : on reste sur la confirmation.
                      } on ExternalSignInException catch (e) {
                        error = externalSignInMessage(t, e);
                      } on ApiException catch (e) {
                        error = switch (e.code) {
                          'WRONG_ACCOUNT' => t.deleteAccountWrongGoogle,
                          'REAUTH_REQUIRED' || 'INVALID_TOKEN' => t.deleteAccountReauth,
                          _ => apiErrorMessage(t, e),
                        };
                      } catch (_) {
                        error = t.errorNetworkRetry;
                      }
                      if (dialogContext.mounted) setDialogState(() => busy = false);
                    },
              child: Text(t.deleteAccountGoogleConfirm, style: const TextStyle(fontWeight: FontWeight.w600)),
            ),
          ],
        );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthProvider>().user;
    final t = AppLocalizations.of(context);
    final topInset = MediaQuery.of(context).padding.top;

    if (user == null) {
      _loadedFor = null;
      return Scaffold(
        backgroundColor: GeoNoteTheme.background,
        body: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: GeoNoteTheme.maxContentWidth - 48),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      t.profileSignInTitle,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: GeoNoteTheme.text),
                    ),
                    const SizedBox(height: 24),
                    const AuthButtons(),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    if (_loadedFor != user.id) {
      _loadedFor = user.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadAll();
      });
    }

    final likes = _myMessages.fold<int>(0, (sum, m) => sum + m.likesCount);
    final zones = (_streak?['total_zones'] as num?)?.toInt() ?? 0;

    return Scaffold(
      backgroundColor: GeoNoteTheme.background,
      body: RefreshIndicator(
        color: GeoNoteTheme.accentText,
        onRefresh: _loadAll,
        child: ContentWidth(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(16, topInset + 14, 16, 24),
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: RoundIconButton(
                  icon: Icons.settings_outlined,
                  tooltip: t.settingsTitle,
                  onPressed: _openSettings,
                ),
              ),
              const SizedBox(height: 10),
              Center(child: GnAvatar(name: user.username, size: 96, color: GeoNoteTheme.accent)),
              const SizedBox(height: 14),
              Semantics(
                header: true,
                child: Text(
                  user.username,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.4,
                    color: GeoNoteTheme.text,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                t.profileMemberSince(monthYear(t, user.createdAt)),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 15, color: GeoNoteTheme.textSecondary),
              ),
              const SizedBox(height: 22),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 16),
                decoration: BoxDecoration(
                  color: GeoNoteTheme.surface,
                  borderRadius: BorderRadius.circular(GeoNoteTheme.radiusCard),
                ),
                child: Row(
                  children: [
                    _Stat(value: '${_myMessages.length}', label: t.profileStatNotes),
                    _Stat(value: '$likes', label: t.profileStatLikes),
                    _Stat(value: '$zones', label: t.profileStatZones),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
                child: Text(t.profileMyNotes,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text)),
              ),
              if (_loading && _myMessages.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (_error && _myMessages.isEmpty)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: t.profileLoadErrorTitle,
                  message: t.profileLoadErrorMessage,
                  actionLabel: t.commonRetry,
                  onAction: _loadAll,
                )
              else if (_myMessages.isEmpty)
                EmptyState(
                  icon: Icons.edit_note_rounded,
                  title: t.profileEmptyTitle,
                  message: t.profileEmptyMessage,
                )
              else
                Container(
                  decoration: BoxDecoration(
                    color: GeoNoteTheme.surface,
                    borderRadius: BorderRadius.circular(GeoNoteTheme.radiusCard),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Material(
                    color: Colors.transparent,
                    child: Column(
                      children: [
                        for (var i = 0; i < _myMessages.length; i++) ...[
                          if (i > 0) const Divider(height: 1, indent: 68),
                          _MyNoteRow(
                            message: _myMessages[i],
                            onTap: () => showMessageSheet(context, _myMessages[i], onRefresh: _loadAll),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Semantics(
        label: '$value $label',
        excludeSemantics: true,
        child: Column(
          children: [
            Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: GeoNoteTheme.text)),
            const SizedBox(height: 2),
            Text(label, style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary)),
          ],
        ),
      ),
    );
  }
}

class _MyNoteRow extends StatelessWidget {
  final Message message;
  final VoidCallback onTap;
  const _MyNoteRow({required this.message, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final m = message;
    final t = AppLocalizations.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(color: GeoNoteTheme.accentSoft, borderRadius: BorderRadius.circular(12)),
              child: Icon(
                m.isMystery
                    ? Icons.lock_outline
                    : m.isCapsule
                        ? Icons.schedule
                        : Icons.location_on_outlined,
                size: 20,
                color: GeoNoteTheme.accent,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    m.content.replaceAll('\n', ' '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500, color: GeoNoteTheme.text),
                  ),
                  Text(
                    '${timeAgo(t, m.createdAt)} · ${t.profileNoteLikes(m.likesCount)}',
                    style: const TextStyle(fontSize: 13, color: GeoNoteTheme.textSecondary),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, size: 22, color: GeoNoteTheme.chevron),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(color: GeoNoteTheme.background, borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: Column(
          children: [
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 50),
              children[i],
            ],
          ],
        ),
      ),
    );
  }
}

class _GroupRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool destructive;

  /// Valeur actuelle, a droite (ex. la langue).
  final String? value;

  /// Petite ligne sous le libelle (ex. l'adresse de contact).
  final String? subtitle;

  const _GroupRow({
    required this.icon,
    required this.label,
    required this.onTap,
    this.destructive = false,
    this.value,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    final color = destructive ? GeoNoteTheme.error : GeoNoteTheme.text;
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              Icon(icon, size: 22, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: color)),
                    if (subtitle != null)
                      Text(subtitle!, style: const TextStyle(fontSize: 14, color: GeoNoteTheme.textSecondary)),
                  ],
                ),
              ),
              if (value != null)
                Text(value!, style: const TextStyle(fontSize: 16, color: GeoNoteTheme.textSecondary)),
              if (!destructive) const Icon(Icons.chevron_right_rounded, size: 22, color: GeoNoteTheme.chevron),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  const _InfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16, color: GeoNoteTheme.text))),
          Text(value, style: const TextStyle(fontSize: 16, color: GeoNoteTheme.textSecondary)),
        ],
      ),
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final String type;
  const _BadgeChip({required this.type});

  @override
  Widget build(BuildContext context) {
    final (String label, IconData icon) = badgeLabel(AppLocalizations.of(context), type);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(color: GeoNoteTheme.accentSoft, borderRadius: BorderRadius.circular(18)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16, color: GeoNoteTheme.accentText),
          const SizedBox(width: 6),
          Text(label,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: GeoNoteTheme.accentText)),
        ],
      ),
    );
  }
}

/// Nom (dans la langue de l'appli) et icone d'un badge. Un type inconnu
/// garde son code, pour ne rien cacher.
(String, IconData) badgeLabel(AppLocalizations t, String type) => switch (type) {
      'first_post' => (t.badgeFirstPost, Icons.star_outline_rounded),
      'explorer_5' => (t.badgeExplorer(5), Icons.explore_outlined),
      'explorer_10' => (t.badgeExplorer(10), Icons.explore_outlined),
      'explorer_25' => (t.badgeExplorer(25), Icons.explore_outlined),
      'streak_3' => (t.badgeStreak(3), Icons.local_fire_department_outlined),
      'streak_7' => (t.badgeStreak(7), Icons.local_fire_department_outlined),
      'streak_30' => (t.badgeStreak(30), Icons.local_fire_department_outlined),
      'mystery_hunter_5' => (t.badgeMysteryHunter(5), Icons.search_rounded),
      'mystery_hunter_25' => (t.badgeMysteryHunter(25), Icons.search_rounded),
      'capsule_creator' => (t.badgeCapsule, Icons.schedule_rounded),
      'local_legend' => (t.badgeLocalLegend, Icons.emoji_events_outlined),
      _ => (type, Icons.military_tech_outlined),
    };
