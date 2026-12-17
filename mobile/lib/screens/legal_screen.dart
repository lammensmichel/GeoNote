import 'package:flutter/material.dart';

import '../config/theme.dart';
import '../l10n/app_localizations.dart';
import '../widgets/ui.dart';

/// Les deux textes legaux (brouillons dans `assets/legal/`, voir
/// `docs/legal/README.md`).
enum LegalDoc { privacy, terms }

/// Langues disponibles, dans l'ordre des boutons.
const legalLanguages = ['fr', 'nl', 'en'];

String legalAssetPath(LegalDoc doc, String lang) => 'assets/legal/${doc.name}.$lang.md';

enum LegalBlockKind { title, heading, bullet, paragraph }

class LegalBlock {
  final LegalBlockKind kind;
  final String text;

  const LegalBlock(this.kind, this.text);

  @override
  bool operator ==(Object other) => other is LegalBlock && other.kind == kind && other.text == text;

  @override
  int get hashCode => Object.hash(kind, text);

  @override
  String toString() => '${kind.name}: $text';
}

/// Lit le petit sous-ensemble de Markdown des textes legaux :
/// `# titre`, `## section`, `- puce`, paragraphes separes par une ligne vide.
/// Pas de dependance en plus pour si peu.
List<LegalBlock> parseLegalMarkdown(String source) {
  final blocks = <LegalBlock>[];
  final paragraph = <String>[];

  void flush() {
    if (paragraph.isNotEmpty) {
      blocks.add(LegalBlock(LegalBlockKind.paragraph, paragraph.join(' ')));
      paragraph.clear();
    }
  }

  for (final raw in source.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      flush();
    } else if (line.startsWith('## ')) {
      flush();
      blocks.add(LegalBlock(LegalBlockKind.heading, line.substring(3).trim()));
    } else if (line.startsWith('# ')) {
      flush();
      blocks.add(LegalBlock(LegalBlockKind.title, line.substring(2).trim()));
    } else if (line.startsWith('- ')) {
      flush();
      blocks.add(LegalBlock(LegalBlockKind.bullet, line.substring(2).trim()));
    } else {
      paragraph.add(line);
    }
  }
  flush();
  return blocks;
}

/// Ouvre l'ecran des textes legaux sur [doc].
Future<void> openLegal(BuildContext context, {LegalDoc doc = LegalDoc.terms}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => LegalScreen(initialDoc: doc)),
  );
}

/// Bouton « Lire les conditions… » place sous les cases de consentement.
class LegalLinkButton extends StatelessWidget {
  /// Texte du bouton ; par defaut « Lire les conditions… » dans la langue de l'appli.
  final String? label;

  const LegalLinkButton({super.key, this.label});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () => openLegal(context),
        style: TextButton.styleFrom(
          foregroundColor: GeoNoteTheme.accentText,
          padding: const EdgeInsets.symmetric(horizontal: 0, vertical: 8),
        ),
        child: Text(
          label ?? AppLocalizations.of(context).legalReadLink,
          style: const TextStyle(fontSize: 14, decoration: TextDecoration.underline),
        ),
      ),
    );
  }
}

/// Ecran « Conditions et confidentialité » : deux onglets, trois langues.
/// Le texte s'ouvre dans la langue de l'appli (ou [initialLanguage]) ;
/// les deux autres langues sont a un tap.
class LegalScreen extends StatefulWidget {
  final LegalDoc initialDoc;
  final String? initialLanguage;

  const LegalScreen({super.key, this.initialDoc = LegalDoc.terms, this.initialLanguage});

  @override
  State<LegalScreen> createState() => _LegalScreenState();
}

class _LegalScreenState extends State<LegalScreen> {
  String? _lang;
  final Map<String, Future<List<LegalBlock>>> _cache = {};

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Choisie une seule fois : ensuite, c'est la puce touchee qui compte.
    if (_lang == null) {
      final wanted = widget.initialLanguage ?? Localizations.localeOf(context).languageCode;
      _lang = legalLanguages.contains(wanted) ? wanted : 'en';
    }
  }

  Future<List<LegalBlock>> _load(LegalDoc doc, String lang) {
    final path = legalAssetPath(doc, lang);
    return _cache.putIfAbsent(
      path,
      () => DefaultAssetBundle.of(context).loadString(path).then(parseLegalMarkdown),
    );
  }

  @override
  Widget build(BuildContext context) {
    final t = AppLocalizations.of(context);
    final lang = _lang!;
    return DefaultTabController(
      length: LegalDoc.values.length,
      initialIndex: widget.initialDoc.index,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          backgroundColor: Colors.white,
          leading: const BackButton(),
          title: Text(t.legalTitle),
          bottom: TabBar(
            labelColor: GeoNoteTheme.text,
            unselectedLabelColor: GeoNoteTheme.textSecondary,
            indicatorColor: GeoNoteTheme.accent,
            tabs: [
              Tab(text: t.legalTabPrivacy),
              Tab(text: t.legalTabTerms),
            ],
          ),
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
                child: Wrap(
                  spacing: 8,
                  children: [
                    for (final code in legalLanguages)
                      ChoiceChip(
                        label: Text(code.toUpperCase()),
                        selected: _lang == code,
                        onSelected: (_) => setState(() => _lang = code),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    for (final doc in LegalDoc.values)
                      FutureBuilder<List<LegalBlock>>(
                        key: ValueKey('${doc.name}-$lang'),
                        future: _load(doc, lang),
                        builder: (context, snapshot) {
                          if (snapshot.hasError) {
                            return Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(t.legalUnavailable),
                              ),
                            );
                          }
                          final blocks = snapshot.data;
                          if (blocks == null) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          return _LegalBody(blocks: blocks);
                        },
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegalBody extends StatelessWidget {
  final List<LegalBlock> blocks;

  const _LegalBody({required this.blocks});

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
      child: ContentWidth(
        maxWidth: GeoNoteTheme.maxContentWidth - 48,
        child: SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [for (final block in blocks) _LegalBlockView(block: block)],
          ),
        ),
      ),
    );
  }
}

class _LegalBlockView extends StatelessWidget {
  final LegalBlock block;

  const _LegalBlockView({required this.block});

  @override
  Widget build(BuildContext context) {
    const body = TextStyle(fontSize: 15, height: 22 / 15, color: GeoNoteTheme.textMuted);
    switch (block.kind) {
      case LegalBlockKind.title:
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Semantics(
            header: true,
            child: Text(
              block.text,
              style: const TextStyle(
                fontSize: 28,
                height: 34 / 28,
                fontWeight: FontWeight.w800,
                color: GeoNoteTheme.text,
              ),
            ),
          ),
        );
      case LegalBlockKind.heading:
        return Padding(
          padding: const EdgeInsets.only(top: 20, bottom: 8),
          child: Semantics(
            header: true,
            child: Text(
              block.text,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: GeoNoteTheme.text),
            ),
          ),
        );
      case LegalBlockKind.bullet:
        return Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: body),
              Expanded(child: Text(block.text, style: body)),
            ],
          ),
        );
      case LegalBlockKind.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(block.text, style: body),
        );
    }
  }
}
