#!/usr/bin/env bash
# Verifie que des migrations SQL sont « additives » : elles ne suppriment ni
# ne reecrivent aucune donnee. Utilise par scripts/migrate.sh --additive-only
# (workflow migrate-prod) : une migration refusee ici reste a appliquer par
# Michel, a la main (docs/migrations.md).
#
# Usage : scripts/check-additive.sh fichier.sql...
# Sortie : 0 si tout est additif, 10 sinon (avec la liste des refus).
#
# Principe : en cas de doute, refuser. Une fausse alerte coute seulement une
# application a la main ; un oubli peut effacer des donnees en production.
# Le texte des chaines '...' et des noms "..." est verifie comme le reste
# (SQL dynamique : EXECUTE 'TRUNCATE ...', corps de fonction AS '...').
#
# Refuse :
#   - DELETE, TRUNCATE, UPDATE, RENAME, RULE, EXECUTE (sauf EXECUTE FUNCTION
#     / PROCEDURE d'un declencheur), partout, y compris dans une fonction ;
#   - DROP, sauf DROP FUNCTION / CONSTRAINT / INDEX / TRIGGER / POLICY / VIEW
#     suivi d'un nom, et ALTER [COLUMN] x DROP DEFAULT / NOT NULL ;
#   - CASCADE, sauf dans une cle etrangere (ON DELETE/UPDATE CASCADE) ;
#   - TYPE dans un ALTER TABLE (changement de type = table reecrite) ;
#   - tout antislash (meta-commandes psql \set, \gexec, \ir, \! ; chaines E'')
#     et les guillemets dollar nommes ($tag$) : seul $$ est accepte ;
#   - une chaine, un nom ou un commentaire /* qui ne se ferme pas.
# Autorise : CREATE, CREATE OR REPLACE, ALTER TABLE ... ADD, INSERT, COMMENT,
# les declencheurs (AFTER INSERT OR DELETE ...), ON DELETE CASCADE.
set -euo pipefail

if [[ $# -eq 0 ]]; then
  echo "Usage : $0 fichier.sql..." >&2
  exit 2
fi

# Texte d'une migration, normalise : sans commentaires, guillemets ' et "
# remplaces par des espaces (leur contenu est garde), en majuscules, sur une
# ligne, chaque mot et chaque ( ) , ; separe par un espace. Les motifs
# peuvent alors s'ecrire " MOT ".
normalize() {
  awk '
    { buf = buf $0 "\n" }
    END {
      out = ""; st = 0   # 0 code, 1 chaine, 2 commentaire --, 3 /* */, 4 nom "..."
      n = length(buf)
      for (i = 1; i <= n; i++) {
        c = substr(buf, i, 1); d = substr(buf, i, 2)
        if (st == 0) {
          if (d == "--") { st = 2; i++ }
          else if (d == "/*") { st = 3; i++ }
          else if (c == "\047") { st = 1; out = out " " }
          else if (c == "\"") { st = 4; out = out " " }
          else out = out c
        } else if (st == 1) {
          if (d == "\047\047") { i++; out = out " " }
          else if (c == "\047") { st = 0; out = out " " }
          else out = out c
        } else if (st == 4) {
          if (d == "\"\"") { i++; out = out " " }
          else if (c == "\"") { st = 0; out = out " " }
          else out = out c
        } else if (st == 2) {
          if (c == "\n") { st = 0; out = out " " }
        } else if (d == "*/") { st = 0; i++; out = out " " }
      }
      if (st == 1 || st == 3 || st == 4) out = out " ?UNTERMINATED? "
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
    -e 's/ EXECUTE (FUNCTION|PROCEDURE) / _trg_exec_ /g' \
    -e 's/ DROP (FUNCTION|CONSTRAINT|INDEX|TRIGGER|POLICY|VIEW) ([^ ;,()])/ _drop_ok_ \2/g' \
    -e 's/ ALTER (COLUMN )?([^ ;,()]+) DROP (DEFAULT|NOT NULL) / ALTER \1\2 _drop_ok_ /g'
}

refused=0
for f in "$@"; do
  if [[ ! -f "$f" ]]; then
    echo "Erreur : fichier introuvable : $f" >&2
    exit 2
  fi
  reasons=()
  if grep -qF -e "\\" "$f"; then
    reasons+=("antislash (meta-commande psql ou chaine E'')")
  fi
  if grep -Eq '\$[A-Za-z_][A-Za-z0-9_]*\$' "$f"; then
    reasons+=("guillemets dollar nommes (\$tag\$)")
  fi
  text="$(normalize "$f" | strip_allowed)"
  for word in DELETE TRUNCATE UPDATE DROP CASCADE RENAME RULE EXECUTE ?UNTERMINATED?; do
    if [[ "$text" == *" $word "* ]]; then
      reasons+=("$word")
    fi
  done
  # Instruction par instruction : TYPE dans un ALTER TABLE.
  if tr ';' '\n' <<<"$text" | grep -Eq '^ *ALTER TABLE .* TYPE( |$)'; then
    reasons+=("ALTER TABLE ... TYPE")
  fi
  if [[ ${#reasons[@]} -gt 0 ]]; then
    printf '  refuse     %s : ' "$(basename "$f")"
    printf '%s' "${reasons[0]}"
    if [[ ${#reasons[@]} -gt 1 ]]; then printf ', %s' "${reasons[@]:1}"; fi
    echo
    refused=1
  fi
done

if [[ "$refused" == 1 ]]; then
  echo "Migration(s) non additive(s) : a appliquer par Michel, a la main (docs/migrations.md)."
  exit 10
fi
