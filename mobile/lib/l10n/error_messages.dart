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
String authApiErrorMessage(AppLocalizations t, ApiException e) {
  switch (e.code) {
    case 'LOGIN_FAILED':
      // 401 : mauvais e-mail ou mot de passe ; 500 : panne cote serveur.
      return e.statusCode == 401 ? t.authErrorWrongCredentials : t.authErrorTryLater;
    case 'USER_EXISTS':
      return t.authErrorUserExists;
    case 'VALIDATION_ERROR':
      return t.authErrorInvalidFields;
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
    case 'RATE_LIMIT':
      return t.errorTooManyRequests;
    default:
      return e.statusCode == 429 ? t.errorTooManyRequests : t.errorGeneric;
  }
}
