import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../providers/locale_provider.dart';
import 'ui.dart';

/// Nom de la langue affichee, pour la ligne « Langue » des Reglages.
String currentLanguageName(BuildContext context) =>
    appLanguageNames[Localizations.localeOf(context).languageCode] ?? 'English';

/// Volet « Langue » : langue du telephone, ou francais, neerlandais, anglais.
Future<void> showLanguageSheet(BuildContext context) {
  return showGnSheet<void>(
    context,
    builder: (sheetContext) {
      final t = AppLocalizations.of(sheetContext);
      final provider = sheetContext.watch<LocaleProvider>();
      final chosen = provider.locale?.languageCode;

      void select(String? code) {
        Navigator.of(sheetContext).pop();
        provider.setLanguage(code);
      }

      return SheetContainer(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(),
            const SizedBox(height: 16),
            Semantics(
              header: true,
              child: Text(
                t.settingsLanguage,
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: GeoNoteTheme.text),
              ),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(color: GeoNoteTheme.background, borderRadius: BorderRadius.circular(16)),
              clipBehavior: Clip.antiAlias,
              child: Material(
                color: Colors.transparent,
                child: Column(
                  children: [
                    _LanguageRow(
                      label: t.languagePhone,
                      selected: chosen == null,
                      onTap: () => select(null),
                    ),
                    for (final code in appLanguageCodes) ...[
                      const Divider(height: 1, indent: 16),
                      _LanguageRow(
                        label: appLanguageNames[code]!,
                        // Lu par le lecteur d'ecran avec la bonne prononciation.
                        locale: Locale(code),
                        selected: chosen == code,
                        onTap: () => select(code),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _LanguageRow extends StatelessWidget {
  final String label;
  final Locale? locale;
  final bool selected;
  final VoidCallback onTap;

  const _LanguageRow({required this.label, required this.selected, required this.onTap, this.locale});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 52),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    label,
                    locale: locale,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, color: GeoNoteTheme.text),
                  ),
                ),
                if (selected) const Icon(Icons.check_rounded, size: 22, color: GeoNoteTheme.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
