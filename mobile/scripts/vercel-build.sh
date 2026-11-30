#!/usr/bin/env bash
# Build de l'appli web sur Vercel (projet geonote-web, racine mobile/).
# Vercel n'a pas Flutter : on installe la meme version que la CI, puis on construit.
# API_URL se regle dans les variables du projet Vercel (pas un secret).
set -euo pipefail

FLUTTER_VERSION="3.50.1"
FLUTTER_DIR="${FLUTTER_DIR:-$HOME/flutter-$FLUTTER_VERSION}"
API_URL="${API_URL:-https://geo-note-pi.vercel.app/api/v1}"
# Domaine de connexion Firebase (meme site que l'appli, voir vercel.json).
FIREBASE_AUTH_DOMAIN="${FIREBASE_AUTH_DOMAIN:-geonote-b77a6.firebaseapp.com}"

if [[ ! -x "$FLUTTER_DIR/bin/flutter" ]]; then
  git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git "$FLUTTER_DIR"
fi
export PATH="$FLUTTER_DIR/bin:$PATH"

flutter --disable-analytics >/dev/null 2>&1 || true
flutter config --no-analytics >/dev/null 2>&1 || true
flutter --version
flutter pub get
flutter build web --release --dart-define=API_URL="$API_URL" --dart-define=FIREBASE_AUTH_DOMAIN="$FIREBASE_AUTH_DOMAIN"
