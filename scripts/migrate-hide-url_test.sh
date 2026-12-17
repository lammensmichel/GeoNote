#!/usr/bin/env bash
# Test de scripts/migrate.sh --hide-url : le journal public ne montre aucune
# donnee, que la migration reussisse ou echoue. Base locale deja migree
# (lance par la CI des migrations). Nettoie ce qu'il cree.
#   DATABASE_URL=postgres://...@localhost/... scripts/migrate-hide-url_test.sh
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SECRET="alice.secret@example.com"
tmp="$(mktemp -d)"
fail=0

sql() { psql "$DATABASE_URL" -X -q -At -v ON_ERROR_STOP=1 -c "$1"; }
cleanup() {
  sql "SET client_min_messages = error; DROP TABLE IF EXISTS ci_hide; DELETE FROM schema_migrations WHERE version = '998_ci_hide';" || true
  rm -rf "$tmp"
}
trap cleanup EXIT

sql "CREATE TABLE ci_hide (email TEXT); INSERT INTO ci_hide VALUES ('$SECRET'), (upper('$SECRET'));"
cp "$DIR"/../backend/migrations/*.up.sql "$tmp"/

# run_case nom code-attendu motif-attendu sql
run_case() {
  local name="$1" want="$2" pattern="$3" code=0
  printf '%s\n' "$4" > "$tmp/998_ci_hide.up.sql"
  MIGRATIONS_DIR="$tmp" "$DIR/migrate.sh" --yes --additive-only --hide-url > "$tmp/log" 2>&1 || code=$?
  if [[ "$code" != "$want" ]]; then
    echo "ECHEC $name : code $code, attendu $want"; fail=1
  fi
  if grep -qiF "$SECRET" "$tmp/log"; then
    echo "ECHEC $name : une donnee est affichee"; fail=1
  fi
  if ! grep -q "$pattern" "$tmp/log"; then
    echo "ECHEC $name : « $pattern » absent du journal"; fail=1
  fi
  if [[ "$fail" == 1 ]]; then cat "$tmp/log"; fi
}

run_case "doublon" 3 "23505" "CREATE UNIQUE INDEX ci_hide_email ON ci_hide (lower(email));"
run_case "conversion" 3 "22P02" "SELECT email::int FROM ci_hide;"
run_case "raise exception" 3 "P0001" \
  "DO \$\$ BEGIN RAISE EXCEPTION 'adresse %', (SELECT min(email) FROM ci_hide); END \$\$;"
run_case "raise warning + select" 0 "^1 migration" \
  "DO \$\$ BEGIN RAISE WARNING 'adresse %', (SELECT min(email) FROM ci_hide); END \$\$; SELECT email FROM ci_hide;"

# Connexion refusee : ni serveur, ni utilisateur, ni mot de passe.
code=0
MIGRATE_DATABASE_URL="postgres://ci_user:ci/pass@127.0.0.1:1/ci_base" \
  "$DIR/migrate.sh" --yes --additive-only --hide-url > "$tmp/log" 2>&1 || code=$?
if [[ "$code" != 2 ]] || grep -Eq 'ci|127\.0\.0\.1' "$tmp/log"; then
  echo "ECHEC connexion : code $code (attendu 2) ou detail affiche"; cat "$tmp/log"; fail=1
fi

if [[ "$fail" == 1 ]]; then exit 1; fi
echo "migrate --hide-url : aucune donnee dans le journal."
