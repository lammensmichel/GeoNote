import 'dart:js_interop';

extension type _Element(JSObject _) implements JSObject {
  external void setAttribute(String name, String value);
}

extension type _Document(JSObject _) implements JSObject {
  external _Element? get documentElement;
}

@JS('document')
external _Document get _document;

/// Met [languageCode] (fr, nl, en) dans l'attribut `lang` de `<html>`.
void setDocumentLanguage(String languageCode) {
  _document.documentElement?.setAttribute('lang', languageCode);
}
