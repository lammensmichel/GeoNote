#!/usr/bin/env bash
# Tests de scripts/check-additive.sh (lances par la CI des migrations).
#   testdata/additive/ok/*.sql      : doivent passer (code 0)
#   testdata/additive/refused/*.sql : doivent etre refuses (code 10)
#   + les migrations additives deja fusionnees (012 a 014).
set -uo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="$DIR/check-additive.sh"
fail=0

expect() {
  local want="$1" f="$2" got
  "$CHECK" "$f" >/dev/null 2>&1
  got=$?
  if [[ "$got" != "$want" ]]; then
    echo "ECHEC $(basename "$f") : code $got, attendu $want"
    fail=1
  fi
}

for f in "$DIR"/testdata/additive/ok/*.sql \
         "$DIR"/../backend/migrations/01[234]_*.up.sql; do
  expect 0 "$f"
done
for f in "$DIR"/testdata/additive/refused/*.sql; do
  expect 10 "$f"
done

if [[ "$fail" == 1 ]]; then
  exit 1
fi
echo "check-additive : tous les cas sont bons."
