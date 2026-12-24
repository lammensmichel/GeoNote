/// Langue de la page web (`<html lang>`), pour les lecteurs d'ecran, la
/// traduction automatique du navigateur et la cesure (#3). Ne fait rien hors
/// du web.
library;

export 'document_language/document_language_stub.dart'
    if (dart.library.js_interop) 'document_language/document_language_web.dart';
