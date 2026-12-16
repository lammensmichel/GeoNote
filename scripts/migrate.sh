#!/usr/bin/env bash
# Applique les migrations SQL de backend/migrations sur une base PostgreSQL
# (Neon en production, Docker en local). Chaque migration est appliquee une
# seule fois : la table schema_migrations garde la liste de ce qui est fait.
#
# Usage :
#   DATABASE_URL=postgres://... scripts/migrate.sh                  # applique ce qui manque
#   DATABASE_URL=postgres://... scripts/migrate.sh --status         # etat, ne change rien
#   DATABASE_URL=postgres://... scripts/migrate.sh --baseline=007   # base deja creee a la main :
#                                     # marque 001 a 007 comme appliquees (pas au-dela)
#   DATABASE_URL=postgres://... scripts/migrate.sh --seed           # + donnees de test
#                                     # (refuse hors base locale)
#   Option --yes : confirme une base distante sans question (ex. automatisation).
#   Option --additive-only : refuse tout (code 10) si une migration a faire
#     supprime ou reecrit des donnees (scripts/check-additive.sh) ; rien
#     n'est applique.
#   Option --hide-url : journal public (CI). N'affiche ni la base visee, ni
#     les lignes lues par une migration, ni le texte des erreurs SQL (il peut
#     citer des donnees) : seulement le fichier, la ligne et le code SQLSTATE.
#
# URL utilisee : MIGRATE_DATABASE_URL, sinon DATABASE_URL. Pour Neon, prendre
# l'URL directe (DATABASE_URL_UNPOOLED dans Vercel), pas celle du pooler.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MIGRATIONS_DIR="${MIGRATIONS_DIR:-$SCRIPT_DIR/../backend/migrations}"

MODE="apply"
WITH_SEED=0
ASSUME_YES=0
ADDITIVE_ONLY=0
HIDE_URL=0
BASELINE_UPTO=""

for arg in "$@"; do
  case "$arg" in
    --status) MODE="status" ;;
    --baseline=*) MODE="baseline"; BASELINE_UPTO="${arg#--baseline=}" ;;
    --baseline)
      echo "Erreur : indiquez la derniere migration deja presente, ex. --baseline=007." >&2
      exit 2 ;;
    --seed) WITH_SEED=1 ;;
    --yes) ASSUME_YES=1 ;;
    --additive-only) ADDITIVE_ONLY=1 ;;
    --hide-url) HIDE_URL=1 ;;
    -h|--help) sed -n '2,22p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Option inconnue : $arg (voir --help)" >&2; exit 2 ;;
  esac
done

if [[ "$MODE" == "baseline" ]] && [[ ! "$BASELINE_UPTO" =~ ^[0-9]{3}$ ]]; then
  echo "Erreur : --baseline attend un numero a 3 chiffres, ex. --baseline=007." >&2
  exit 2
fi

DB_URL="${MIGRATE_DATABASE_URL:-${DATABASE_URL:-}}"
if [[ -z "$DB_URL" ]]; then
  echo "Erreur : DATABASE_URL n'est pas defini." >&2
  exit 1
fi

if ! command -v psql >/dev/null 2>&1; then
  echo "Erreur : psql est introuvable. Installez le client PostgreSQL." >&2
  exit 1
fi

if [[ ! -d "$MIGRATIONS_DIR" ]]; then
  echo "Erreur : dossier de migrations introuvable : $MIGRATIONS_DIR" >&2
  exit 1
fi

# Vrai seulement pour une URL postgres:// dont l'hote est cette machine.
# Les chaines "cle=valeur" et les URL avec host=/hostaddr= en parametre
# (qui remplacent l'hote) sont considerees comme distantes.
is_local_db() {
  local url="$1" rest hostport host
  [[ "$url" =~ ^postgres(ql)?:// ]] || return 1
  [[ "$url" =~ [?\&](host|hostaddr|service)= ]] && return 1
  rest="${url#*://}"
  hostport="${rest%%[/?]*}"
  hostport="${hostport##*@}"
  [[ "$hostport" == *,* ]] && return 1
  if [[ "$hostport" == \[* ]]; then
    host="${hostport%%]*}]"
  else
    host="${hostport%%:*}"
  fi
  [[ "$host" == "localhost" || "$host" == "127.0.0.1" || "$host" == "[::1]" ]]
}

redacted_url() {
  if [[ "$1" =~ ^postgres(ql)?:// ]]; then
    sed -E 's#://.*@#://***@#; s#\?.*$##' <<<"$1"
  else
    echo "(chaine de connexion masquee)"
  fi
}

if [[ "$WITH_SEED" == 1 ]] && ! is_local_db "$DB_URL"; then
  echo "Erreur : --seed est refuse sur une base qui n'est pas locale (comptes de test au mot de passe connu)." >&2
  exit 1
fi

if [[ "$HIDE_URL" == 1 ]]; then
  echo "Base : (masquee)"
else
  echo "Base : $(redacted_url "$DB_URL")"
fi

# Une base distante (Neon...) doit etre confirmee avant toute modification.
if [[ "$MODE" != "status" ]] && ! is_local_db "$DB_URL" && [[ "$ASSUME_YES" != 1 ]]; then
  if [[ -t 0 ]]; then
    read -r -p "Base distante. Tapez 'oui' pour continuer : " answer
    if [[ "$answer" != "oui" ]]; then
      echo "Annule." >&2
      exit 1
    fi
  else
    echo "Erreur : base distante sans terminal. Relancez avec --yes si c'est voulu." >&2
    exit 1
  fi
fi

# VERBOSITY=sqlstate et pas terse : meme le message court peut citer une
# valeur (« invalid input syntax for type integer: "..." », RAISE EXCEPTION).
VERBOSITY="default"
if [[ "$HIDE_URL" == 1 ]]; then
  VERBOSITY="sqlstate"
fi

run_psql() {
  psql "$DB_URL" -X -q -v ON_ERROR_STOP=1 -v VERBOSITY="$VERBOSITY" "$@"
}

# Une erreur de connexion cite le serveur, son adresse IP, l'utilisateur (et
# un bout du mot de passe si l'URL est mal encodee) : rien de tout ca ici.
if [[ "$HIDE_URL" == 1 ]] && ! run_psql -c "SELECT 1;" >/dev/null 2>&1; then
  echo "Erreur : connexion a la base impossible (detail masque, journal public). Verifiez l'URL et que la base repond." >&2
  exit 2
fi

# Applique un fichier et l'enregistre dans une seule transaction : en cas
# d'erreur, rien n'est garde. lock_timeout : plutot echouer que bloquer l'API
# derriere un verrou qui attend. Le verrou consultatif est celui de l'API
# (backend/internal/dbmigrate, migrations au demarrage) : les deux ne
# travaillent jamais en meme temps. Sous ce verrou, schema_migrations est
# relue : si l'API vient d'appliquer la meme migration, elle est sautee
# (ligne SKIP_MARKER sur la sortie) au lieu de faire echouer le script.
SKIP_MARKER="__migrate_sh_deja_appliquee__"
apply_file() {
  run_psql -1 -v mig_file="$1" -v mig_version="$2" -v skip_marker="$SKIP_MARKER" -f - <<'SQL'
SET LOCAL client_min_messages = warning;
SELECT pg_advisory_xact_lock(7202612110072) AS mig_lock \gset
SELECT EXISTS (SELECT 1 FROM schema_migrations WHERE version = :'mig_version') AS mig_done \gset
\if :mig_done
\echo :skip_marker
\else
SET LOCAL lock_timeout = '10s';
\i :mig_file
INSERT INTO schema_migrations (version) VALUES (:'mig_version');
\endif
SQL
}

query() {
  run_psql -A -t -c "$1"
}

# Seules les donnees de test (NNN_seed_data) sont exclues par defaut.
is_seed() {
  [[ "$1" =~ ^[0-9]{3}_seed_data$ ]]
}

# Liste des migrations, triee par nom (001_, 002_, ...).
# Boucle plutot que mapfile : le bash 3.2 livre avec macOS n'a pas mapfile.
FILES=()
while IFS= read -r f; do
  FILES+=("$f")
done < <(find "$MIGRATIONS_DIR" -maxdepth 1 -type f -name '*.up.sql' | LC_ALL=C sort)
if [[ ${#FILES[@]} -eq 0 ]]; then
  echo "Aucune migration trouvee dans $MIGRATIONS_DIR." >&2
  exit 1
fi

for f in "${FILES[@]}"; do
  v="$(basename "$f" .up.sql)"
  if [[ ! "$v" =~ ^[0-9]{3}_[a-z0-9_]+$ ]]; then
    echo "Erreur : nom de migration invalide : $(basename "$f") (attendu : 008_mon_sujet.up.sql)" >&2
    exit 1
  fi
  # Le script entoure chaque fichier d'une transaction : un BEGIN/COMMIT
  # explicite ou un CONCURRENTLY la casserait (application partielle).
  if grep -Eiq '^[[:space:]]*(BEGIN|COMMIT|ROLLBACK|START[[:space:]]+TRANSACTION)[[:space:]]*;|CONCURRENTLY' "$f"; then
    echo "Erreur : $(basename "$f") contient BEGIN/COMMIT ou CONCURRENTLY, interdit dans une migration." >&2
    exit 1
  fi
done

has_table="$(query "SELECT to_regclass('public.schema_migrations') IS NOT NULL;")"
has_users="$(query "SELECT to_regclass('public.users') IS NOT NULL;")"
if [[ "$has_table" != "t" ]] && [[ "$MODE" != "status" ]]; then
  query "CREATE TABLE IF NOT EXISTS schema_migrations (
           version TEXT PRIMARY KEY,
           applied_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
         );" >/dev/null
  has_table="t"
fi

APPLIED=""
if [[ "$has_table" == "t" ]]; then
  APPLIED="$(query "SELECT version FROM schema_migrations;")"
fi

is_applied() {
  grep -qxF "$1" <<<"$APPLIED"
}

case "$MODE" in
  status)
    if [[ -z "$APPLIED" ]] && [[ "$has_users" == "t" ]]; then
      echo "Attention : la base contient des tables mais aucune migration enregistree (voir --baseline)."
    fi
    pending=0
    for f in "${FILES[@]}"; do
      v="$(basename "$f" .up.sql)"
      if is_applied "$v"; then
        echo "  applique   $v"
      elif is_seed "$v"; then
        echo "  ignore     $v (donnees de test, avec --seed en local)"
      else
        echo "  a faire    $v"
        pending=$((pending + 1))
      fi
    done
    echo "$pending migration(s) a appliquer."
    ;;

  baseline)
    if [[ "$has_users" != "t" ]]; then
      echo "Erreur : la base est vide. --baseline sert seulement pour une base deja creee ; lancez le script sans option." >&2
      exit 1
    fi
    seed_present="$(query "SELECT EXISTS (SELECT 1 FROM users WHERE email = 'alice@test.com');")"
    to_mark=()
    for f in "${FILES[@]}"; do
      v="$(basename "$f" .up.sql)"
      if [[ "${v:0:3}" > "$BASELINE_UPTO" ]] || is_applied "$v"; then
        continue
      fi
      # Les donnees de test ne sont marquees que si elles sont deja la.
      if is_seed "$v" && [[ "$seed_present" != "t" ]]; then
        continue
      fi
      to_mark+=("('$v')")
    done
    # Une seule transaction, sous le verrou de l'API (dbmigrate) : tout ou
    # rien, et jamais pendant qu'elle applique une migration. Les noms sont
    # surs (verifies plus haut : ^[0-9]{3}_[a-z0-9_]+$).
    if [[ ${#to_mark[@]} -gt 0 ]]; then
      values="$(IFS=,; echo "${to_mark[*]}")"
      marked="$(run_psql -A -t -1 \
        -c "SELECT pg_advisory_xact_lock(7202612110072);" \
        -c "INSERT INTO schema_migrations (version) VALUES $values ON CONFLICT DO NOTHING RETURNING version;")"
      while IFS= read -r v; do
        # La premiere ligne (vide) est le resultat du verrou.
        if [[ "$v" =~ ^[0-9]{3}_ ]]; then
          echo "  marque     $v"
        fi
      done <<<"$marked"
    fi
    echo "Migrations jusqu'a $BASELINE_UPTO marquees comme appliquees. Lancez maintenant le script sans option pour la suite."
    ;;

  apply)
    if [[ -z "$APPLIED" ]] && [[ "$has_users" == "t" ]]; then
      echo "Erreur : la base contient deja des tables mais aucune migration n'est enregistree." >&2
      echo "Verifiez quelle est la derniere migration presente, puis : scripts/migrate.sh --baseline=NNN" >&2
      exit 1
    fi
    if [[ "$ADDITIVE_ONLY" == 1 ]]; then
      # Toutes les migrations a faire sont verifiees avant d'en appliquer
      # une seule : un refus laisse la base telle quelle.
      todo=()
      for f in "${FILES[@]}"; do
        v="$(basename "$f" .up.sql)"
        if ! is_applied "$v" && { ! is_seed "$v" || [[ "$WITH_SEED" == 1 ]]; }; then
          todo+=("$f")
        fi
      done
      if [[ ${#todo[@]} -gt 0 ]]; then
        "$SCRIPT_DIR/check-additive.sh" "${todo[@]}" || exit $?
      fi
    fi
    count=0
    for f in "${FILES[@]}"; do
      v="$(basename "$f" .up.sql)"
      if is_applied "$v"; then
        continue
      fi
      if is_seed "$v" && [[ "$WITH_SEED" != 1 ]]; then
        continue
      fi
      echo "  application $v"
      code=0
      out="$(apply_file "$f" "$v")" || code=$?
      if [[ "$code" != 0 ]]; then
        if [[ "$HIDE_URL" == 1 ]]; then
          echo "Erreur : $v a echoue, rien n'est garde de cette migration. Detail masque (journal public) : voir le code SQLSTATE ci-dessus, ou relancer a la main (docs/migrations.md)." >&2
        elif [[ -n "$out" ]]; then
          printf '%s\n' "$out"
        fi
        exit "$code"
      fi
      if grep -qxF "$SKIP_MARKER" <<<"$out"; then
        echo "  deja faite $v (appliquee entre-temps par l'API, ignoree)"
        continue
      fi
      # Journal public : rien de ce que la migration affiche (lignes lues).
      if [[ "$HIDE_URL" != 1 ]] && [[ -n "$out" ]]; then
        printf '%s\n' "$out"
      fi
      count=$((count + 1))
    done
    postgis="$(query "SELECT count(*) FROM pg_extension WHERE extname = 'postgis';")"
    if [[ "$postgis" != "1" ]]; then
      echo "Erreur : l'extension PostGIS n'est pas active sur cette base." >&2
      exit 1
    fi
    echo "$count migration(s) appliquee(s). PostGIS est actif."
    ;;
esac
