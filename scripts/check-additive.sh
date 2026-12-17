#!/usr/bin/env bash
# Verifie que des migrations SQL sont « additives » : elles ne suppriment ni
# ne reecrivent aucune donnee. Utilise par scripts/migrate.sh --additive-only
# (workflow migrate-prod) : une migration refusee ici reste a appliquer par
# Michel, a la main (docs/migrations.md).
# Copie en Go : backend/internal/dbmigrate/additive.go (migrations au
# demarrage de l'API). Changer l'un = changer l'autre ; le test Go
# TestCheckAdditiveMatchesScript compare les deux sur les memes cas.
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
#   - TYPE dans un ALTER TABLE, meme dans un bloc DO ou une fonction
#     (changement de type = table reecrite) ;
#   - DropGeometryColumn, DropGeometryTable, UpdateGeometrySRID (PostGIS),
#     lo_unlink, SET SCHEMA, SET UNLOGGED ;
#   - COMMIT, ROLLBACK, ABORT partout, et BEGIN, START, END ou PREPARE en debut
#     d'instruction hors $$ : migrate.sh gere la transaction, un COMMIT au
#     milieu laisserait une migration a moitie appliquee ;
#   - tout antislash (meta-commandes psql \set, \gexec, \ir, \! ; chaines E'')
#     et les guillemets dollar nommes ($tag$) : seul $$ est accepte, et pas
#     colle a un mot (a$$ est un nom pour PostgreSQL, pas une ouverture) ;
#   - une chaine, un nom ou un commentaire /* qui ne se ferme pas ;
#   - deux chaines '...' separees seulement par des espaces et un retour a
#     la ligne (PostgreSQL les colle : 'DEL'<ligne>'ETE' = 'DELETE').
# Autorise : CREATE, CREATE OR REPLACE, ALTER TABLE ... ADD, INSERT, COMMENT,
# les declencheurs (AFTER INSERT OR DELETE ...), ON DELETE CASCADE.
set -euo pipefail

# Octet par octet : memes classes de caracteres sur toutes les machines.
export LC_ALL=C

if [[ $# -eq 0 ]]; then
  echo "Usage : $0 fichier.sql..." >&2
  exit 2
fi

# Texte d'une migration, normalise : sans commentaires, guillemets ', " et $$
# remplaces par des espaces (leur contenu est garde), en majuscules, sur une
# ligne, chaque mot et chaque signe separe par un espace. Les motifs peuvent
# alors s'ecrire " MOT ". Un ; dans une chaine ou un nom devient ? : il ne
# termine pas l'instruction.
# Lecture comme PostgreSQL : les commentaires /* */ s'imbriquent, un retour
# chariot termine un commentaire --, et $$ ferme toujours le corps ouvert par
# $$, meme au milieu d'un commentaire ou d'une chaine de ce corps.
normalize() {
  awk '
    function emit(c) {
      if (c == ";" && (st == 1 || st == 4)) c = "?"
      if (c ~ /[[:punct:]]/ && c != "_" && c != "$") c = " " c " "
      out = out c
      if (!body && st == 0) top = top c
    }
    NR == 1 { sub(/^\357\273\277/, "") }   # BOM : ignore par psql
    { buf = buf $0 "\n" }
    END {
      out = ""; st = 0   # 0 code, 1 chaine, 2 commentaire --, 3 /* */, 4 nom "..."
      body = 0; depth = 0; prev = ""; bad = ""; cont = 0
      n = length(buf)
      for (i = 1; i <= n; i++) {
        c = substr(buf, i, 1); d = substr(buf, i, 2)
        if (d == "$$" && (body || st == 0)) {
          if (!body && prev ~ /[^[:punct:][:space:]]|[_$]/) bad = bad " __GLUED_DOLLAR__ "
          body = !body; st = 0; depth = 0; i++; out = out " "; prev = ""; cont = 0
          continue
        }
        if (st == 0) {
          # Deux chaines separees par un retour a la ligne = une seule
          # chaine pour PostgreSQL : un mot interdit pourrait y etre coupe.
          if (cont) {
            if (c == "\n" || c == "\r") cont = 2
            else if (c == "\047") { if (cont == 2) bad = bad " __STRING_CONTINUATION__ "; cont = 0 }
            else if (c !~ /[ \t\f\v]/ && d != "--" && d != "/*") cont = 0
          }
          prev = c
          if (d == "--") { st = 2; i++; out = out " "; top = top " " }
          else if (d == "/*") { st = 3; depth = 1; i++; out = out " "; top = top " " }
          else if (c == "\047") { st = 1; out = out " " }
          else if (c == "\"") { st = 4; out = out " " }
          else emit(c)
        } else if (st == 1) {
          if (d == "\047\047") { i++; out = out " " }
          else if (c == "\047") { st = 0; out = out " "; cont = 1 }
          else emit(c)
        } else if (st == 4) {
          if (d == "\"\"") { i++; out = out " " }
          else if (c == "\"") { st = 0; out = out " " }
          else emit(c)
        } else if (st == 2) {
          if (c == "\n" || c == "\r") { st = 0; prev = ""; if (cont) cont = 2 }
        } else if (cont && (c == "\n" || c == "\r")) {
          cont = 2
        } else if (d == "/*") { depth++; i++ }
        else if (d == "*/") {
          i++; depth--
          if (depth == 0) { st = 0; prev = "" }
        }
      }
      # Debut de chaque instruction hors $$, chaines et commentaires.
      k = split(toupper(top), stmts, ";")
      for (i = 1; i <= k; i++)
        if (stmts[i] ~ /^[[:space:]]*(BEGIN|START|END|PREPARE)([[:space:]]|$)/) bad = bad " __TRANSACTION__ "
      if (body || st == 1 || st == 3 || st == 4) bad = bad " __UNTERMINATED__ "
      print out bad
    }' "$1" \
    | tr '\n\r\t\f\v' '     ' \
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
    -e 's/ DROP (FUNCTION|CONSTRAINT|INDEX|TRIGGER|POLICY|VIEW) (_|[^[:punct:][:space:]])/ _drop_ok_ \2/g' \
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
  # Un nom de tag peut contenir des lettres accentuees (octets non ASCII).
  # shellcheck disable=SC2016 # motif litteral, rien a remplacer
  if grep -aEq '\$([A-Za-z_]|[^[:print:][:space:]])([A-Za-z0-9_]|[^[:print:][:space:]])*\$' "$f"; then
    reasons+=("guillemets dollar nommes (\$tag\$)")
  fi
  text="$(normalize "$f" | strip_allowed)"
  for word in DELETE TRUNCATE UPDATE DROP CASCADE RENAME RULE EXECUTE \
              DROPGEOMETRYCOLUMN DROPGEOMETRYTABLE UPDATEGEOMETRYSRID LO_UNLINK \
              "SET SCHEMA" "SET UNLOGGED" COMMIT ROLLBACK ABORT \
              __TRANSACTION__ __UNTERMINATED__ __GLUED_DOLLAR__ \
              __STRING_CONTINUATION__; do
    if [[ "$text" == *" $word "* ]]; then
      reasons+=("$word")
    fi
  done
  # Instruction par instruction : TYPE dans un ALTER TABLE, ou qu'il soit
  # (DO $$ ... IF ... THEN ALTER TABLE ...). grep -c lit tout : avec
  # pipefail, grep -q pourrait couper tr et masquer un refus. Une colonne
  # nommee « type » (ADD COLUMN type, CHECK (type IN ...)) est acceptee.
  if [[ "$(tr ';' '\n' <<<"$text" \
    | sed -E 's/ ADD COLUMN (IF NOT EXISTS )?TYPE / _col_ /g; s/ \( TYPE / ( _col_ /g' \
    | grep -aEc ' ALTER TABLE .* TYPE( |$)' || true)" != 0 ]]; then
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
