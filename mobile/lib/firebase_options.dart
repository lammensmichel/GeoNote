// Configuration Firebase (projet geonote-b77a6), ecrite a la main sans
// `flutterfire configure`. Les valeurs web sont publiques par nature : elles
// identifient le projet, la securite vient des domaines autorises dans la
// console Firebase et de la verification du jeton par l'API.
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart' show kIsWeb;

class DefaultFirebaseOptions {
  /// Options de la plateforme courante. Seul le web est configure pour
  /// l'instant.
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) return web;
    // TODO(android): l'appli Firebase Android `be.geonote.app` existe, mais
    // il manque son google-services.json (a telecharger depuis la console
    // Firebase, jamais invente) et les empreintes SHA-1/SHA-256 de la cle de
    // signature. Ajouter ensuite ici les FirebaseOptions Android.
    // TODO(ios): creer l'appli iOS dans la console Firebase.
    throw UnsupportedError(
      'Connexion Google pas encore configuree sur cette plateforme.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyArosIEYSZlExLUS_Qg76EAwxo9pQ5wHgQ',
    appId: '1:510325354762:web:26299389bdfebf38884af3',
    messagingSenderId: '510325354762',
    projectId: 'geonote-b77a6',
    // Domaine de l'appli quand le build le donne (Vercel redirige /__/auth/*
    // vers Firebase, voir mobile/vercel.json) : la connexion Google reste
    // sur le meme site, ce que Firefox et Safari exigent pour leurs cookies.
    authDomain: String.fromEnvironment(
      'FIREBASE_AUTH_DOMAIN',
      defaultValue: 'geonote-b77a6.firebaseapp.com',
    ),
    storageBucket: 'geonote-b77a6.firebasestorage.app',
    measurementId: 'G-562KL66EHK',
  );
}
