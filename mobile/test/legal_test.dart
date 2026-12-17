import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/screens/legal_screen.dart';
import 'package:geonote/screens/welcome_screen.dart';

import 'widgets/test_helpers.dart';

void main() {
  group('parseLegalMarkdown', () {
    test('titre, sections, puces et paragraphes sur plusieurs lignes', () {
      const source = '# Titre\n\nUn paragraphe\nsur deux lignes.\n\n## Section\n\n- point un\n- point deux\nFin.\n';
      expect(parseLegalMarkdown(source), const [
        LegalBlock(LegalBlockKind.title, 'Titre'),
        LegalBlock(LegalBlockKind.paragraph, 'Un paragraphe sur deux lignes.'),
        LegalBlock(LegalBlockKind.heading, 'Section'),
        LegalBlock(LegalBlockKind.bullet, 'point un'),
        LegalBlock(LegalBlockKind.bullet, 'point deux'),
        LegalBlock(LegalBlockKind.paragraph, 'Fin.'),
      ]);
    });

    test('texte vide : aucun bloc', () {
      expect(parseLegalMarkdown('\n\n'), isEmpty);
    });
  });

  test('les 6 textes existent, commencent par un titre et ont les memes sections', () {
    for (final doc in LegalDoc.values) {
      final sectionCounts = <String, int>{};
      for (final lang in legalLanguages) {
        final file = File(legalAssetPath(doc, lang));
        expect(file.existsSync(), isTrue, reason: file.path);
        final blocks = parseLegalMarkdown(file.readAsStringSync());
        expect(blocks.first.kind, LegalBlockKind.title, reason: file.path);
        expect(blocks.where((b) => b.kind == LegalBlockKind.title), hasLength(1), reason: file.path);
        sectionCounts[lang] = blocks.where((b) => b.kind == LegalBlockKind.heading).length;
      }
      // Une traduction a qui il manque une section se voit ici.
      expect(sectionCounts.values.toSet(), hasLength(1), reason: '${doc.name}: $sectionCounts');
    }
  });

  testWidgets('ecran : onglets et changement de langue', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(_withFileAssets(const LegalScreen(initialDoc: LegalDoc.privacy))));
    await tester.pumpAndSettle();

    expect(find.text('Politique de confidentialité'), findsOneWidget);

    await tester.tap(find.text('Conditions'));
    await tester.pumpAndSettle();
    expect(find.text("Conditions d'utilisation"), findsOneWidget);

    await tester.tap(find.text('NL'));
    await tester.pumpAndSettle();
    expect(find.text('Gebruiksvoorwaarden'), findsOneWidget);

    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();
    expect(find.text('Terms of use'), findsOneWidget);
  });

  testWidgets("ecran : s'ouvre dans la langue de l'appli", (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(_withFileAssets(const LegalScreen()), locale: const Locale('nl')));
    await tester.pumpAndSettle();

    expect(find.text('Voorwaarden en privacy'), findsOneWidget);
    expect(find.text('Gebruiksvoorwaarden'), findsOneWidget);
  });

  testWidgets('ecran : langue de l\'appli sans texte → anglais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(_withFileAssets(const LegalScreen()), locale: const Locale('de')));
    await tester.pumpAndSettle();

    expect(find.text('Terms of use'), findsOneWidget);
  });

  testWidgets('Bienvenue : la phrase « En continuant… » ouvre les textes', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const WelcomeScreen()));

    await tester.tap(find.textContaining('En continuant'));
    await _pumpRoute(tester);

    expect(find.byType(LegalScreen), findsOneWidget);
  });

  testWidgets('bouton « Lire les conditions… »', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const Scaffold(body: Center(child: LegalLinkButton()))));

    await tester.tap(find.byType(LegalLinkButton));
    await _pumpRoute(tester);

    expect(find.byType(LegalScreen), findsOneWidget);
  });
}

/// Laisse passer l'animation d'ouverture de l'ecran. Pas de pumpAndSettle :
/// l'indicateur de chargement du texte tourne tant que l'asset n'est pas lu
/// (le contenu est verifie par le test « ecran : onglets… »).
Future<void> _pumpRoute(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
}

/// Les textes lus directement sur le disque. Le bundle de test passe par un
/// canal de plateforme dont la premiere lecture d'un fichier ne se termine pas
/// toujours sous le temps simule de pumpAndSettle (l'indicateur de chargement
/// tourne alors sans fin).
Widget _withFileAssets(Widget child) => DefaultAssetBundle(bundle: _FileAssetBundle(), child: child);

class _FileAssetBundle extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => ByteData.sublistView(File(key).readAsBytesSync());

  @override
  Future<String> loadString(String key, {bool cache = true}) async => File(key).readAsStringSync();
}
