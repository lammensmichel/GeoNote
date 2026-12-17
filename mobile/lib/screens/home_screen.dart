import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../providers/auth_provider.dart';
import '../providers/messages_provider.dart';
import '../widgets/auth_buttons.dart';
import '../widgets/create_sheet.dart';
import 'activity_screen.dart';
import 'feed_screen.dart';
import 'map_screen.dart';
import 'profile_screen.dart';

/// Les 4 onglets (Carte, Autour, Activité, Moi) et le bouton + au centre.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// 0 Carte, 1 Autour, 2 Activité, 3 Moi.
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Retour dans l'appli apres une deconnexion : rien du compte precedent.
    context.read<MessagesProvider>().clear();
  }

  void _select(int index) {
    if (index == 3 && !context.read<AuthProvider>().isLoggedIn) {
      showSignInSheet(context, reason: 'voir votre profil et vos notes');
      return;
    }
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = context.watch<AuthProvider>().isLoggedIn;
    // Deconnecte depuis l'onglet Moi : retour a la carte.
    final index = (!loggedIn && _index == 3) ? 0 : _index;

    return Scaffold(
      body: IndexedStack(
        index: index,
        children: [
          MapScreen(active: index == 0),
          FeedScreen(active: index == 1),
          ActivityScreen(active: index == 2),
          const ProfileScreen(),
        ],
      ),
      bottomNavigationBar: _BottomBar(
        index: index,
        onSelect: _select,
        onCompose: () => openComposer(context),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback onCompose;

  const _BottomBar({required this.index, required this.onSelect, required this.onCompose});

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    return Semantics(
      container: true,
      label: t.navMain,
      child: Container(
        decoration: const BoxDecoration(
          color: Color(0xF0FFFFFF),
          border: Border(top: BorderSide(color: GeoNoteTheme.separator)),
        ),
        child: SafeArea(
          top: false,
          // Sans barre systeme (web, ordinateur) : un peu d'air sous les libelles.
          minimum: const EdgeInsets.only(bottom: 8),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: GeoNoteTheme.maxContentWidth),
              child: SizedBox(
                height: 62,
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _NavItem(
                      icon: Icons.map_outlined,
                      activeIcon: Icons.map,
                      label: t.navMap,
                      selected: index == 0,
                      onTap: () => onSelect(0),
                    ),
                    _NavItem(
                      icon: Icons.format_list_bulleted,
                      activeIcon: Icons.format_list_bulleted,
                      label: t.navNearby,
                      selected: index == 1,
                      onTap: () => onSelect(1),
                    ),
                    _ComposeButton(onTap: onCompose),
                    _NavItem(
                      icon: Icons.notifications_none_rounded,
                      activeIcon: Icons.notifications_rounded,
                      label: t.navActivity,
                      selected: index == 2,
                      onTap: () => onSelect(2),
                    ),
                    _NavItem(
                      icon: Icons.person_outline_rounded,
                      activeIcon: Icons.person_rounded,
                      label: t.navMe,
                      selected: index == 3,
                      onTap: () => onSelect(3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _NavItem({
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // Icone en accent (forme, 3:1 suffit) ; libelle en accent fonce (texte).
    final iconColor = selected ? GeoNoteTheme.accent : GeoNoteTheme.textSecondary;
    final textColor = selected ? GeoNoteTheme.accentText : GeoNoteTheme.textSecondary;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 32,
        child: SizedBox(
          width: 64,
          height: 54,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Icon(selected ? activeIcon : icon, size: 26, color: iconColor),
              const SizedBox(height: 3),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: textColor),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ComposeButton extends StatelessWidget {
  final VoidCallback onTap;
  const _ComposeButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final label = AppLocalizations.of(context).navCompose;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Tooltip(
        message: label,
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(color: Color(0x59F2542D), blurRadius: 16, offset: Offset(0, 6)),
              ],
            ),
            child: Material(
              color: GeoNoteTheme.accent,
              shape: const CircleBorder(),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: const SizedBox(
                  width: 56,
                  height: 56,
                  child: Icon(Icons.add_rounded, size: 30, color: Colors.white),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
