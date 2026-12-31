import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geonote/l10n/app_localizations.dart';
import 'package:geonote/l10n/error_messages.dart';
import 'package:geonote/screens/email_auth_screen.dart';
import 'package:geonote/services/api_service.dart';
import 'package:geonote/services/external_sign_in.dart';
import 'package:geonote/widgets/auth_buttons.dart';

import '../widgets/test_helpers.dart';

void main() {
  final fr = lookupAppLocalizations(const Locale('fr'));
  final en = lookupAppLocalizations(const Locale('en'));
  final nl = lookupAppLocalizations(const Locale('nl'));

  group('authApiErrorMessage', () {
    test("le texte du serveur (en francais) n'est jamais affiche", () {
      const e = ApiException('Erreur interne du serveur', statusCode: 500, code: 'SOMETHING_NEW');
      expect(authApiErrorMessage(en, e), en.errorGeneric);
      expect(authApiErrorMessage(nl, e), nl.errorGeneric);
    });

    test('LOGIN_FAILED : 401 = identifiants, 500 = plus tard', () {
      expect(
        authApiErrorMessage(en, const ApiException('identifiants invalides', statusCode: 401, code: 'LOGIN_FAILED')),
        'Wrong email or password.',
      );
      expect(
        authApiErrorMessage(fr, const ApiException('x', statusCode: 500, code: 'LOGIN_FAILED')),
        fr.authErrorTryLater,
      );
    });

    test('codes connus et limite de requetes', () {
      expect(authApiErrorMessage(fr, const ApiException('x', code: 'USER_EXISTS')), fr.authErrorUserExists);
      expect(authApiErrorMessage(nl, const ApiException('x', code: 'USERNAME_TAKEN')), nl.authErrorUsernameTaken);
      expect(authApiErrorMessage(en, const ApiException('x', code: 'USERNAME_REQUIRED')), en.emailErrorUsername);
      expect(authApiErrorMessage(fr, const ApiException('x', code: 'VALIDATION_ERROR'), register: true),
          fr.authErrorInvalidFields);
      // Hors inscription (connexion, Google) : pas de rappel des regles d'inscription.
      expect(authApiErrorMessage(fr, const ApiException('x', code: 'VALIDATION_ERROR')), fr.errorInvalidRequest);
      expect(authApiErrorMessage(fr, const ApiException('x', code: 'EMAIL_IN_USE')), fr.authErrorEmailInUse);
      expect(authApiErrorMessage(fr, const ApiException('x', statusCode: 429, code: 'RATE_LIMIT')),
          fr.errorTooManyRequests);
      expect(authApiErrorMessage(fr, const ApiException('x', statusCode: 429)), fr.errorTooManyRequests);
      // #89 : compte banni, a la connexion
      expect(authApiErrorMessage(nl, const ApiException('x', statusCode: 403, code: 'ACCOUNT_BANNED')),
          nl.errorAccountBanned);
    });
  });

  group('apiErrorMessage', () {
    test("le texte du serveur n'est jamais affiche", () {
      for (final t in [fr, nl, en]) {
        const e = ApiException('Erreur serveur', statusCode: 500, code: 'CREATE_ERROR');
        expect(apiErrorMessage(t, e), t.errorGeneric, reason: t.localeName);
      }
    });

    test('codes connus, puis statut HTTP', () {
      // #89 : compte banni, en publiant
      expect(apiErrorMessage(en, const ApiException('x', statusCode: 403, code: 'ACCOUNT_BANNED')),
          en.errorAccountBanned);
      expect(apiErrorMessage(en, const ApiException('x', statusCode: 429, code: 'SPAM_LIMIT')),
          en.errorTooManyRequests);
      expect(apiErrorMessage(en, const ApiException('x', statusCode: 400, code: 'VALIDATION_ERROR')),
          en.errorInvalidRequest);
      expect(apiErrorMessage(nl, const ApiException('x', statusCode: 404, code: 'NOT_FOUND')), nl.errorNoteGone);
      expect(apiErrorMessage(fr, const ApiException('x', statusCode: 422, code: 'CONTENT_NOT_ALLOWED')),
          fr.errorContentNotAllowed);
      expect(apiErrorMessage(nl, const ApiException('x', statusCode: 422, code: 'CONTACT_NOT_ALLOWED')),
          nl.errorContactNotAllowed);
      expect(apiErrorMessage(fr, const ApiException('x', statusCode: 401, code: 'AUTH_INVALID')),
          fr.errorSessionExpired);
      expect(apiErrorMessage(fr, const ApiException('x', statusCode: 404, code: 'USER_NOT_FOUND')),
          fr.errorSessionExpired);
      expect(apiErrorMessage(fr, const ApiException('x', statusCode: 429)), fr.errorTooManyRequests);
      expect(apiErrorMessage(fr, const ApiException('x', statusCode: 401)), fr.errorSessionExpired);
      // 404 sans code : on ne sait pas ce qui manque, message general.
      expect(apiErrorMessage(fr, const ApiException('x', statusCode: 404)), fr.errorGeneric);
    });
  });

  test('externalSignInMessage : un texte par erreur, dans chaque langue', () {
    for (final t in [fr, nl, en]) {
      final texts = {
        for (final error in ExternalSignInError.values) externalSignInMessage(t, ExternalSignInException(error)),
      };
      expect(texts, hasLength(ExternalSignInError.values.length), reason: t.localeName);
    }
    expect(
      externalSignInMessage(nl, const ExternalSignInException(ExternalSignInError.network)),
      'Geen internetverbinding. Probeer opnieuw.',
    );
  });

  test('volet de connexion : un titre par raison', () {
    for (final t in [fr, nl, en]) {
      final titles = {for (final r in SignInReason.values) signInTitle(t, r)};
      expect(titles, hasLength(SignInReason.values.length), reason: t.localeName);
    }
  });

  testWidgets('ecran e-mail en anglais', (tester) async {
    usePhoneSize(tester);
    await tester.pumpWidget(wrap(const EmailAuthScreen(), locale: const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Email address'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    await tester.tap(find.text('Sign up'));
    await tester.pumpAndSettle();
    expect(find.text('Create an account'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);

    // Envoi sans pseudo : erreur locale, dans la langue de l'appli.
    await tester.tap(find.widgetWithText(FilledButton, 'Create my account'));
    await tester.pump();
    expect(find.text('Choose a username.'), findsOneWidget);
  });
}
