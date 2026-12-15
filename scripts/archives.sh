#!/bin/bash
# Cette commande ne s'exécute ni au déploiement, ni depuis l'application.
set -euo pipefail
umask 077
stop() { printf '%s\n' "$1" >&2; exit 1; }
for tool in age; do command -v "$tool" >/dev/null || stop "$tool est requis."; done

case "${1:-}" in
  sauvegarder)
    command -v pg_dump >/dev/null || stop "Installez les outils PostgreSQL."
    [ -n "${PGSERVICE:-}" ] || stop "Indiquez le service PostgreSQL source dans PGSERVICE."
    directory="$HOME/Library/Application Support/Eventy/Archives"
    mkdir -p "$directory"
    temporary=$(mktemp "$directory/.eventy.XXXXXXXX")
    trap 'unlink "$temporary"' EXIT
    output="$directory/eventy-$(date -u +%Y%m%dT%H%M%SZ).dump.age"
    # Pas de dump en clair sur disque. Un échec du producteur invalide le pipeline.
    pg_dump --no-password --format=custom --data-only --no-owner --no-acl --strict-names \
      --table=public.events --table=public.guests --table=public.tickets --table=public.activity \
      | age --passphrase > "$temporary"
    ln "$temporary" "$output"
    printf 'Archive chiffrée enregistrée dans %s\n' "$output"
    ;;
  restaurer-local)
    command -v pg_restore >/dev/null || stop "Installez les outils PostgreSQL."
    archive=${2:-}
    [ -f "$archive" ] || stop "Indiquez une archive Eventy existante."
    # Destination volontairement fixe et locale, sans configuration de la source.
    # Une base de reprise déjà peuplée est refusée.
    localdb() {
      env -i PATH="$PATH" HOME="$HOME" PGHOST=/tmp PGPORT=5432 PGDATABASE=eventy_reprise "$@"
    }
    empty=$(localdb psql -X -w -At -v ON_ERROR_STOP=1 -c \
      'select not (exists(select from public.events) or exists(select from public.guests) or exists(select from public.tickets) or exists(select from public.activity))')
    [ "$empty" = t ] || stop "La base locale de reprise doit être vide."
    age --decrypt "$archive" | localdb pg_restore --no-password --no-owner --no-acl \
      --data-only --single-transaction --exit-on-error --dbname=eventy_reprise
    printf '%s\n' "Restauration locale terminée."
    ;;
  *)
    stop "Utilisation : bash scripts/archives.sh sauvegarder | restaurer-local fichier.dump.age"
    ;;
esac
