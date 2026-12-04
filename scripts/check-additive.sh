#!/usr/bin/env bash
# Verifie que des migrations SQL sont « additives » : elles ne suppriment ni
# ne reecrivent aucune donnee. Utilise par scripts/migrate.sh --additive-only
# (workflow migrate-prod) : une migration refusee ici reste a appliquer par
# Michel, a la main (docs/migrations.md).
#
# Usage : scripts/check-additive.sh fichier.sql...
# Sortie : 0 si tout est additif, 3 sinon (avec la liste des refus).
#
# Refuse (hors commentaires et chaines '...') :
#   - DELETE, TRUNCATE, UPDATE (y compris dans le corps d'une fonction :
#     prudence, une fausse alerte coute seulement une application a la main) ;
#   - DROP, sauf DROP FUNCTION / CONSTRAINT / INDEX / TRIGGER / POLICY /
#     DEFAULT / NOT NULL / VIEW (aucune donnee n'y est stockee) ;
#   - CASCADE, sauf dans une cle etrangere (ON DELETE/UPDATE CASCADE) ;
#   - changement de type d'une colonne (ALTER COLUMN ... TYPE), qui reecrit
#     la table.
# Autorise : CREATE, CREATE OR REPLACE, ALTER TABLE ... ADD, INSERT,
# les declencheurs (AFTER INSERT OR DELETE ...), ON DELETE CASCADE.
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage : $0 fichier.sql..." >&2
  exit 2
fi

# Texte d'une migration, normalise pour la recherche : sans commentaires ni
# chaines, en majuscules, sur une ligne, chaque mot et chaque ( ) , ; separe
# par un espace. Les motifs ci-dessous peuvent alors s'ecrire " MOT ".
# Un fichier dont une chaine ou un commentaire /* ne se ferme pas donne
# « ?UNTERMINATED? » : il est refuse (analyse impossible).
normalize() {
  awk '
    { buf = buf $0 "\n" }
    END {
      out = ""; st = 0   # 0 code, 1 chaine, 2 commentaire --, 3 commentaire /* */
      n = length(buf)
      for (i = 1; i <= n; i++) {
        c = substr(buf, i, 1); d = substr(buf, i, 2)
        if (st == 0) {
          if (d == "--") { st = 2; i++ }
          else if (d == "/*") { st = 3; i++ }
          else if (c == "\047") { st = 1; out = out " " }
          else out = out c
        } else if (st == 1) {
          if (d == "\047\047") i++
          else if (c == "\047") st = 0
        } else if (st == 2) {
          if (c == "\n") { st = 0; out = out " " }
        } else if (d == "*/") { st = 0; i++; out = out " " }
      }
      if (st == 1 || st == 3) out = out " ?UNTERMINATED? "
      print out
    }' "$1" \
    | tr '\n\r\t' '   ' \
    | sed -E 's/([(),;])/ \1 /g' \
    | tr '[:lower:]' '[:upper:]' \
    | tr -s ' ' \
    | sed -E 's/^/ /; s/$/ /'
}

# Retire les formes sans risque avant de chercher les mots interdits.
# Deux passes : deux formes collees (ON DELETE CASCADE ON UPDATE CASCADE)
# partagent un espace, sed n'en remplace qu'une sur deux par passe.
strip_allowed() {
  strip_allowed_once | strip_allowed_once
}

strip_allowed_once() {
  sed -E \
    -e 's/ ON (DELETE|UPDATE) (CASCADE|RESTRICT|NO ACTION|SET NULL|SET DEFAULT) / _fk_ /g' \
    -e 's/ (BEFORE|AFTER|INSTEAD OF) (INSERT|UPDATE|DELETE|TRUNCATE)( OF [^ ]+( , [^ ]+)*)?( OR (INSERT|UPDATE|DELETE|TRUNCATE)( OF [^ ]+( , [^ ]+)*)?)* / _trg_ /g' \
    -e 's/ DROP (FUNCTION|CONSTRAINT|INDEX|TRIGGER|POLICY|DEFAULT|NOT NULL|VIEW) / _drop_ok_ /g'
}

refused=0
for f in "$@"; do
  if [[ ! -f "$f" ]]; then
    echo "Erreur : fichier introuvable : $f" >&2
    exit 2
  fi
  text="$(normalize "$f" | strip_allowed)"
  reasons=()
  for word in DELETE TRUNCATE UPDATE DROP CASCADE ?UNTERMINATED?; do
    if [[ "$text" == *" $word "* ]]; then
      reasons+=("$word")
    fi
  done
  if [[ "$text" =~ \ ALTER\ (COLUMN\ )?[^\ ]+\ (SET\ DATA\ )?TYPE\  ]]; then
    reasons+=("ALTER COLUMN ... TYPE")
  fi
  if [[ ${#reasons[@]} -gt 0 ]]; then
    echo "  refuse     $(basename "$f") : ${reasons[*]}"
    refused=1
  fi
done

if [[ "$refused" == 1 ]]; then
  echo "Migration(s) non additive(s) : a appliquer par Michel, a la main (docs/migrations.md)."
  exit 3
fi
