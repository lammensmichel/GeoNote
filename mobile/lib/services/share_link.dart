import '../models/message.dart';

/// Adresse de l'appli web dans les liens partages, choisie au build :
///   flutter build web --dart-define=APP_URL=https://app.exemple.be
/// Sans APP_URL : l'adresse Vercel actuelle (le domaine definitif n'est pas
/// encore achete, #24).
const String appUrl = String.fromEnvironment(
  'APP_URL',
  defaultValue: 'https://geonote-web-nine.vercel.app',
);

final RegExp _uuid = RegExp(
  r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
);

/// Lien qui ouvre la note dans l'appli web : `<APP_URL>/n/<id>`.
String noteLink(String id, {String base = appUrl}) {
  final b = base.endsWith('/') ? base.substring(0, base.length - 1) : base;
  return '$b/n/${Uri.encodeComponent(id)}';
}

/// Identifiant de la note d'un lien `/n/<id>` (adresse de la page au
/// demarrage de l'appli web), ou null pour toute autre adresse.
String? sharedNoteIdFrom(Uri uri) {
  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 2 || segments[0] != 'n') return null;
  final id = segments[1];
  return _uuid.hasMatch(id) ? id.toLowerCase() : null;
}

/// « Partager » n'existe que pour les notes publiques et deja visibles : une
/// note privee, reservee aux amis ou une capsule pas encore ouverte ne
/// s'ouvrirait chez personne.
bool canShare(Message m) => m.visibility == 'public' && !m.isCapsulePending;

/// Texte partage pour une note (bouton « Partager »). Un mystere n'envoie
/// jamais son texte, meme deja ouvert : il faut aller sur place pour le lire.
String shareTextFor(Message m, {String base = appUrl}) {
  final link = noteLink(m.id, base: base);
  if (m.isMystery) {
    return 'Une note mystère vous attend sur GeoNote : allez sur place pour la lire !\n$link';
  }
  if (m.isCapsulePending) {
    return "Une capsule temporelle s'ouvre bientôt sur GeoNote.\n$link";
  }
  return '${m.content}\n\nDécouvrez cette note sur GeoNote : $link';
}

String? _pendingSharedNoteId;

/// Retient la note du lien qui a ouvert l'appli web, pour la carte.
void setPendingSharedNote(String? id) => _pendingSharedNoteId = id;

/// Vrai tant qu'une note de lien attend d'etre ouverte.
bool get hasPendingSharedNote => _pendingSharedNoteId != null;

/// Rend la note du lien une seule fois : apres une deconnexion puis un
/// retour dans l'appli, elle ne se rouvre pas.
String? takePendingSharedNote() {
  final id = _pendingSharedNoteId;
  _pendingSharedNoteId = null;
  return id;
}
