import '../services/api_service.dart';
import '../services/external_sign_in.dart';
import 'app_localizations.dart';

/// Texte, dans la langue de l'appli, d'un echec de connexion Google.
String externalSignInMessage(AppLocalizations t, ExternalSignInException e) {
  return switch (e.error) {
    ExternalSignInError.unavailableOnDevice => t.googleErrorUnavailableOnDevice,
    ExternalSignInError.unavailableNow => t.googleErrorUnavailableNow,
    ExternalSignInError.incomplete => t.googleErrorIncomplete,
    ExternalSignInError.popupBlocked => t.googleErrorPopupBlocked,
    ExternalSignInError.network => t.googleErrorNetwork,
    ExternalSignInError.unavailableHere => t.googleErrorUnavailableHere,
    ExternalSignInError.accountDisabled => t.googleErrorAccountDisabled,
    ExternalSignInError.failed => t.googleErrorFailed,
  };
}

/// Texte, dans la langue de l'appli, d'une erreur de l'API pendant la
/// connexion ou l'inscription. Le texte du serveur (en francais) n'est
/// jamais affiche : un code inconnu donne un message general.
/// [register] : vrai pendant l'inscription par e-mail ; seule elle rappelle
/// les regles des champs pour `VALIDATION_ERROR`.
String authApiErrorMessage(AppLocalizations t, ApiException e, {bool register = false}) {
  switch (e.code) {
    case 'LOGIN_FAILED':
      // 401 : mauvais e-mail ou mot de passe ; 500 : panne cote serveur.
      return e.statusCode == 401 ? t.authErrorWrongCredentials : t.authErrorTryLater;
    case 'USER_EXISTS':
      return t.authErrorUserExists;
    case 'VALIDATION_ERROR':
      return register ? t.authErrorInvalidFields : t.errorInvalidRequest;
    case 'REGISTER_FAILED':
      return t.authErrorTryLater;
    case 'EXTERNAL_AUTH_DISABLED':
      return t.authErrorGoogleDisabled;
    case 'INVALID_TOKEN':
      return t.authErrorInvalidToken;
    case 'EMAIL_IN_USE':
      return t.authErrorEmailInUse;
    case 'EMAIL_REQUIRED':
      return t.authErrorEmailRequired;
    case 'CONSENT_REQUIRED':
      return t.authErrorConsentRequired;
    case 'USERNAME_REQUIRED':
      return t.emailErrorUsername;
    case 'USERNAME_TAKEN':
      return t.authErrorUsernameTaken;
    case 'RATE_LIMIT':
      return t.errorTooManyRequests;
    case 'ACCOUNT_BANNED':
      return t.errorAccountBanned;
    default:
      return e.statusCode == 429 ? t.errorTooManyRequests : t.errorGeneric;
  }
}

/// Texte, dans la langue de l'appli, d'une erreur de l'API hors connexion
/// (publier, ouvrir un mystere, signaler, supprimer son compte...). Le texte
/// du serveur n'est jamais affiche : un code inconnu donne un message general.
String apiErrorMessage(AppLocalizations t, ApiException e) {
  switch (e.code) {
    case 'RATE_LIMIT':
    case 'SPAM_LIMIT':
      return t.errorTooManyRequests;
    case 'VALIDATION_ERROR':
    case 'INVALID_JSON':
      return t.errorInvalidRequest;
    case 'NOT_FOUND':
      return t.errorNoteGone;
    case 'CONTENT_NOT_ALLOWED':
      return t.errorContentNotAllowed;
    case 'CONTACT_NOT_ALLOWED':
      return t.errorContactNotAllowed;
    case 'RULES_NOT_ACCEPTED':
    case 'RULES_OUTDATED':
      return t.errorRulesNotAccepted;
    case 'ACCOUNT_BANNED':
      return t.errorAccountBanned;
    case 'AUTH_REQUIRED':
    case 'AUTH_INVALID':
    case 'USER_NOT_FOUND':
      return t.errorSessionExpired;
  }
  return switch (e.statusCode) {
    429 => t.errorTooManyRequests,
    401 => t.errorSessionExpired,
    _ => t.errorGeneric,
  };
}
