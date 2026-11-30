import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/providers/auth_provider.dart';
import 'package:geonote/screens/email_auth_screen.dart';
import 'package:geonote/screens/welcome_screen.dart';
import 'package:geonote/services/external_sign_in.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('affiche les boutons de la maquette', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const WelcomeScreen()));

    expect(find.text('GeoNote'), findsOneWidget);
    expect(find.text('Continuer avec Apple'), findsOneWidget);
    expect(find.text('Continuer avec Google'), findsOneWidget);
    expect(find.text('Continuer avec Facebook'), findsOneWidget);
    expect(find.text('Continuer avec un e-mail'), findsOneWidget);
    expect(find.text("Regarder d'abord, sans compte"), findsOneWidget);
  });

  testWidgets('Apple, Facebook : « Bientôt disponible »', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const Scaffold(body: WelcomeScreen())));

    for (final label in ['Continuer avec Apple', 'Continuer avec Facebook']) {
      await tester.tap(find.text(label));
      await tester.pump();
      expect(find.text('Bientôt disponible'), findsOneWidget, reason: label);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    }
  });

  testWidgets('Google : fenêtre fermée, rien ne se passe', (tester) async {
    usePhoneSize(tester);
    final google = _FakeSignIn(const ExternalSignInCancelled());
    await tester.pumpWidget(wrap(const Scaffold(body: WelcomeScreen()), auth: AuthProvider(externalSignIn: google)));

    await tester.tap(find.text('Continuer avec Google'));
    await tester.pumpAndSettle();

    expect(google.calls, 1);
    expect(find.byType(SnackBar), findsNothing);
    expect(find.text('Bientôt disponible'), findsNothing);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets('Google : erreur affichée en français', (tester) async {
    usePhoneSize(tester);
    final google = _FakeSignIn(const ExternalSignInException('Pas de connexion internet. Réessayez.'));
    await tester.pumpWidget(wrap(const Scaffold(body: WelcomeScreen()), auth: AuthProvider(externalSignIn: google)));

    await tester.tap(find.text('Continuer avec Google'));
    await tester.pump();

    expect(find.text('Pas de connexion internet. Réessayez.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pumpAndSettle();
  });

  testWidgets('« e-mail » ouvre la connexion par e-mail', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const WelcomeScreen()));

    await tester.tap(find.text('Continuer avec un e-mail'));
    await tester.pumpAndSettle();

    expect(find.byType(EmailAuthScreen), findsOneWidget);
    expect(find.text('Adresse e-mail'), findsOneWidget);

    // Passage a l'inscription : pseudo et consentements.
    await tester.tap(find.text("S'inscrire"));
    await tester.pumpAndSettle();
    expect(find.text('Pseudo'), findsOneWidget);
    expect(find.text("J'ai 16 ans ou plus"), findsOneWidget);
  });

  testWidgets('« sans compte » passe en mode invité', (tester) async {
    usePhoneSize(tester);
    final auth = AuthProvider();
    await tester.pumpWidget(wrap(const WelcomeScreen(), auth: auth));

    expect(auth.isGuest, isFalse);
    await tester.tap(find.text("Regarder d'abord, sans compte"));
    await tester.pump();
    expect(auth.isGuest, isTrue);
  });

  testWidgets('reste centré et étroit sur grand écran', (tester) async {
    tester.view.physicalSize = const Size(1440, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(wrap(const WelcomeScreen()));

    final width = tester.getSize(find.text('Continuer avec Apple').hitTestable()).width;
    final button = tester.getSize(find.ancestor(
      of: find.text('Continuer avec Apple'),
      matching: find.byType(TextButton),
    ));
    expect(width, lessThan(480));
    expect(button.width, lessThanOrEqualTo(480));
  });
}

class _FakeSignIn implements ExternalSignIn {
  final Exception error;
  int calls = 0;
  _FakeSignIn(this.error);

  @override
  Future<String> googleIdToken() async {
    calls++;
    throw error;
  }
}
