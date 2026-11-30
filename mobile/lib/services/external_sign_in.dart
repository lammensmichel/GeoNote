import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

import '../firebase_options.dart';

/// L'utilisateur a ferme la fenetre Google : on ne fait rien.
class ExternalSignInCancelled implements Exception {
  const ExternalSignInCancelled();
}

/// Echec de la connexion externe, avec un message pour l'utilisateur.
class ExternalSignInException implements Exception {
  final String message;
  const ExternalSignInException(this.message);

  @override
  String toString() => message;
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
      throw const ExternalSignInException(
        "La connexion Google n'est pas encore disponible sur cet appareil.",
      );
    } catch (_) {
      throw const ExternalSignInException(
        'Connexion Google impossible pour le moment. Réessayez plus tard.',
      );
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
        throw const ExternalSignInException('Connexion Google incomplète. Réessayez.');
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
        return const ExternalSignInException(
          'Votre navigateur a bloqué la fenêtre Google. Autorisez les fenêtres pour ce site, puis réessayez.',
        );
      case 'network-request-failed':
        return const ExternalSignInException('Pas de connexion internet. Réessayez.');
      case 'unauthorized-domain':
      case 'operation-not-allowed':
        return const ExternalSignInException(
          "La connexion Google n'est pas encore disponible ici.",
        );
      case 'user-disabled':
        return const ExternalSignInException('Ce compte Google a été désactivé.');
      default:
        return const ExternalSignInException('Connexion Google impossible. Réessayez.');
    }
  }
}
