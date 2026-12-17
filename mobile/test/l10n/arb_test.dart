import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Les 3 fichiers de traduction ont les memes cles, toutes remplies, avec
/// les memes {parametres}.
void main() {
  Map<String, dynamic> load(String lang) =>
      jsonDecode(File('lib/l10n/app_$lang.arb').readAsStringSync()) as Map<String, dynamic>;

  Map<String, String> messages(Map<String, dynamic> arb) => {
        for (final e in arb.entries)
          if (!e.key.startsWith('@')) e.key: e.value as String,
      };

  Set<String> placeholders(String text) =>
      RegExp(r'\{(\w+)').allMatches(text).map((m) => m.group(1)!).toSet();

  final fr = messages(load('fr'));

  test('le francais (reference) a des textes', () {
    expect(fr, isNotEmpty);
    expect(load('fr')['@@locale'], 'fr');
  });

  for (final lang in ['nl', 'en']) {
    test('$lang : memes cles et memes parametres que le francais', () {
      final arb = load(lang);
      expect(arb['@@locale'], lang);
      final other = messages(arb);
      expect(other.keys.toSet(), fr.keys.toSet());
      for (final key in fr.keys) {
        expect(other[key]!.trim(), isNotEmpty, reason: key);
        expect(placeholders(other[key]!), placeholders(fr[key]!), reason: key);
      }
    });
  }
}
