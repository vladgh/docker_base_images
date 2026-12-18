#!/usr/bin/env bash

# Bash strict mode
set -euo pipefail
IFS=$'\n\t'

# DEBUG
[ -z "${DEBUG:-}" ] || set -x

# VARs
export TZ="${TZ:-}"
export PUID="${PUID:-100}"
export PGID="${PGID:-101}"
export PIDFILE="${PIDFILE:-/minidlna/minidlna.pid}"
export CONFFILE="${CONFFILE:-/minidlna/minidlna.conf}"
export FORCE_SCAN="${FORCE_SCAN:-false}"
export FORCE_REBUILD="${FORCE_REBUILD:-false}"

# Remove old pid if it exists
[ -f "$PIDFILE" ] && rm -f "$PIDFILE"

if [[ "$(id -u)" -eq 0 && -w /etc ]]; then
  echo '=== Set user and group identifier'
  groupmod --non-unique --gid "$PGID" minidlna
  usermod --non-unique --uid "$PUID" minidlna

  if [[ -n "$TZ" ]]; then
    echo '=== Set timezone'
    setup-timezone -z "$TZ"
  fi
fi

echo '=== Set standard configuration'
export MINIDLNA_DB_DIR="${MINIDLNA_DB_DIR:-/minidlna/cache}"
export MINIDLNA_LOG_DIR="${MINIDLNA_LOG_DIR:-/minidlna}"
export MINIDLNA_INOTIFY="${MINIDLNA_INOTIFY:-yes}"
export MINIDLNA_NOTIFY_INTERVAL="${MINIDLNA_NOTIFY_INTERVAL:-895}"
export MINIDLNA_ROOT_CONTAINER="${MINIDLNA_ROOT_CONTAINER:-.}"

# Validate MINIDLNA_ROOT_CONTAINER
if [[ ! "$MINIDLNA_ROOT_CONTAINER" =~ ^(\.|B|M|V|P)$ ]]; then
  echo "Invalid MINIDLNA_ROOT_CONTAINER value: $MINIDLNA_ROOT_CONTAINER. Must be one of: ., B, M, V, P. Falling back to default '.'" >&2
  export MINIDLNA_ROOT_CONTAINER="."
fi

mkdir -p /minidlna/ "${MINIDLNA_DB_DIR}" "${MINIDLNA_LOG_DIR}"

if [[ ! -e "$CONFFILE" || -w "$CONFFILE" ]]; then
  echo '=== Set configuration from environment variables'
  : > "$CONFFILE"
  for VAR in $(env); do
    if [[ "$VAR" =~ ^MINIDLNA_ ]]; then
      if [[ "$VAR" =~ ^MINIDLNA_MEDIA_DIR ]]; then
        minidlna_name='media_dir'
      else
        minidlna_name=$(echo "$VAR" | sed -r "s/MINIDLNA_(.*)=.*/\\1/g" | tr '[:upper:]' '[:lower:]')
      fi
      minidlna_value=$(echo "$VAR" | sed -r "s/.*=(.*)/\\1/g")
      echo "${minidlna_name}=${minidlna_value}" >> "$CONFFILE"
    fi
  done
fi

if [[ "$(id -u)" -eq 0 ]]; then
  echo '=== Set permissions'
  chown -R "${PUID}:${PGID}" /minidlna/ "${MINIDLNA_DB_DIR}" "${MINIDLNA_LOG_DIR}"
fi

echo '=== Generate scan/rebuild flags'
if [[ "$FORCE_SCAN" == true ]]; then
  set -- -r "$@"
fi
if [[ "$FORCE_REBUILD" == true ]]; then
  set -- -R "$@"
fi

echo '=== Start daemon'
if [[ "$(id -u)" -eq 0 ]]; then
  exec su-exec "${PUID}:${PGID}" /usr/sbin/minidlnad -f "$CONFFILE" -P "$PIDFILE" -S "$@"
else
  exec /usr/sbin/minidlnad -f "$CONFFILE" -P "$PIDFILE" -S "$@"
fi
