import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../firebase_options.dart';

/// L'utilisateur a ferme la fenetre Google : on ne fait rien.
class ExternalSignInCancelled implements Exception {
  const ExternalSignInCancelled();
}

/// Raison d'un echec de connexion externe. Le texte affiche vient des
/// fichiers de traduction (`externalSignInMessage` dans `l10n/error_messages.dart`).
enum ExternalSignInError {
  /// Firebase n'est pas configure pour cette plateforme.
  unavailableOnDevice,

  /// Firebase n'a pas pu demarrer.
  unavailableNow,

  /// Google n'a pas renvoye de jeton.
  incomplete,

  /// Le navigateur a bloque la fenetre Google.
  popupBlocked,

  /// Pas de reseau.
  network,

  /// Domaine ou fournisseur pas autorise dans Firebase.
  unavailableHere,

  /// Compte Google desactive.
  accountDisabled,

  /// Toute autre erreur.
  failed,
}

/// Echec de la connexion externe.
class ExternalSignInException implements Exception {
  final ExternalSignInError error;
  const ExternalSignInException(this.error);

  @override
  String toString() => 'ExternalSignInException(${error.name})';
}

/// Connexion par un fournisseur externe : renvoie un jeton d'identite
/// Firebase, que l'API GeoNote verifie (POST /auth/firebase).
abstract class ExternalSignIn {
  /// Leve [ExternalSignInCancelled] ou [ExternalSignInException].
  Future<String> googleIdToken();
}

/// Connexion Google via Firebase Authentication.
class FirebaseExternalSignIn implements ExternalSignIn {
  Future<FirebaseAuth> _auth() async {
    if (Firebase.apps.isEmpty) {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    }
    return FirebaseAuth.instance;
  }

  @override
  Future<String> googleIdToken() async {
    final FirebaseAuth auth;
    try {
      auth = await _auth();
    } on UnsupportedError {
      throw const ExternalSignInException(ExternalSignInError.unavailableOnDevice);
    } catch (_) {
      throw const ExternalSignInException(ExternalSignInError.unavailableNow);
    }

    final provider = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
    try {
      final UserCredential credential;
      if (kIsWeb) {
        credential = await auth.signInWithPopup(provider);
      } else {
        // TODO(android/ios): signInWithProvider ouvre Google dans un onglet
        // du navigateur. A tester une fois google-services.json (Android) et
        // GoogleService-Info.plist (iOS) ajoutes ; sinon passer au paquet
        // google_sign_in pour l'ecran natif.
        credential = await auth.signInWithProvider(provider);
      }
      final token = await credential.user?.getIdToken();
      if (token == null || token.isEmpty) {
        throw const ExternalSignInException(ExternalSignInError.incomplete);
      }
      return token;
    } on FirebaseAuthException catch (e) {
      throw _translate(e);
    } finally {
      // La session GeoNote est le jeton de l'API : on ne garde pas de
      // session Firebase (le jeton obtenu reste valable une heure).
      try {
        await auth.signOut();
      } catch (_) {
        // Sans importance : rien n'est garde cote Firebase.
      }
    }
  }

  static Exception _translate(FirebaseAuthException e) {
    switch (e.code) {
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'user-cancelled':
      case 'web-context-canceled':
      case 'canceled':
        return const ExternalSignInCancelled();
      case 'popup-blocked':
        return const ExternalSignInException(ExternalSignInError.popupBlocked);
      case 'network-request-failed':
        return const ExternalSignInException(ExternalSignInError.network);
      case 'unauthorized-domain':
      case 'operation-not-allowed':
        return const ExternalSignInException(ExternalSignInError.unavailableHere);
      case 'user-disabled':
        return const ExternalSignInException(ExternalSignInError.accountDisabled);
      default:
        return const ExternalSignInException(ExternalSignInError.failed);
    }
  }
}
