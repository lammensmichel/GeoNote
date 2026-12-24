import 'package:flutter/widgets.dart';

import '../services/document_language.dart';

/// Garde `<html lang>` de l'appli web egal a la langue affichee (#3) : au
/// demarrage puis a chaque changement de langue (Reglages ou telephone).
/// A placer sous `Localizations`, par exemple dans `MaterialApp.builder`.
class DocumentLanguage extends StatefulWidget {
  final Widget child;

  /// Ecrit la langue dans la page ; remplace dans les tests.
  final void Function(String languageCode) apply;

  const DocumentLanguage({
    super.key,
    required this.child,
    this.apply = setDocumentLanguage,
  });

  @override
  State<DocumentLanguage> createState() => _DocumentLanguageState();
}

class _DocumentLanguageState extends State<DocumentLanguage> {
  String? _applied;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final code = Localizations.localeOf(context).languageCode;
    if (code == _applied) return;
    _applied = code;
    widget.apply(code);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
