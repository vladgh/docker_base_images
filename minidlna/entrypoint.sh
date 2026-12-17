#!/usr/bin/env bash

# Bash strict mode
set -euo pipefail
IFS=$'\n\t'

# DEBUG
[ -z "${DEBUG:-}" ] || set -x

# Detect execution privileges
IS_ROOT=false
if [[ "$(id -u)" -eq 0 ]]; then
  IS_ROOT=true
fi

# Detect whether user explicitly supplied MINIDLNA_* variables before applying defaults
user_minidlna_vars=("${!MINIDLNA_@}")
has_user_minidlna_env=false
if [[ "${#user_minidlna_vars[@]}" -gt 0 ]]; then
  has_user_minidlna_env=true
fi

# VARs
export TZ="${TZ:-}"
export PUID="${PUID:-100}"
export PGID="${PGID:-101}"
export DATA_DIR="${DATA_DIR:-/minidlna}"
export PIDFILE="${PIDFILE:-${DATA_DIR}/minidlna.pid}"
export CONFIG_FILE="${CONFIG_FILE:-}"
export FORCE_SCAN="${FORCE_SCAN:-false}"
export FORCE_REBUILD="${FORCE_REBUILD:-false}"

# Remove old pid if it exists
if [[ -f "$PIDFILE" ]]; then
  rm -f "$PIDFILE"
fi

if [[ "$IS_ROOT" == true && -w /etc ]]; then
  echo '=== Set user and group identifier'
  groupmod --non-unique --gid "$PGID" minidlna
  usermod --non-unique --uid "$PUID" minidlna
fi

if [[ -n "$TZ" ]]; then
  if [[ "$IS_ROOT" == true && -w /etc ]]; then
    echo '=== Set timezone'
    setup-timezone -z "$TZ"
  else
    echo '=== Skipping setup-timezone (non-root or read-only /etc); relying on TZ environment variable' >&2
  fi
fi

echo '=== Set standard configuration'
export MINIDLNA_DB_DIR="${MINIDLNA_DB_DIR:-${DATA_DIR}/cache}"
export MINIDLNA_LOG_DIR="${MINIDLNA_LOG_DIR:-${DATA_DIR}}"
export MINIDLNA_INOTIFY="${MINIDLNA_INOTIFY:-yes}"
export MINIDLNA_NOTIFY_INTERVAL="${MINIDLNA_NOTIFY_INTERVAL:-895}"
export MINIDLNA_ROOT_CONTAINER="${MINIDLNA_ROOT_CONTAINER:-.}"

# Validate MINIDLNA_ROOT_CONTAINER
if [[ ! "$MINIDLNA_ROOT_CONTAINER" =~ ^(\.|B|M|V|P)$ ]]; then
  echo "Invalid MINIDLNA_ROOT_CONTAINER value: $MINIDLNA_ROOT_CONTAINER. Must be one of: ., B, M, V, P. Falling back to default '.'" >&2
  export MINIDLNA_ROOT_CONTAINER="."
fi

# Resolve configuration file path
if [[ -z "$CONFIG_FILE" ]]; then
  if [[ -e /etc/minidlna.conf || -w /etc ]]; then
    CONFIG_FILE='/etc/minidlna.conf'
  else
    CONFIG_FILE="${DATA_DIR}/minidlna.conf"
  fi
fi

config_dir="$(dirname "$CONFIG_FILE")"
pid_dir="$(dirname "$PIDFILE")"

# Determine whether config file should be generated from environment variables
generate_config=false
if [[ -e "$CONFIG_FILE" ]]; then
  if [[ -w "$CONFIG_FILE" ]]; then
    generate_config=true
  fi
else
  if [[ ! -d "$config_dir" ]]; then
    mkdir -p "$config_dir" 2>/dev/null || true
  fi
  if [[ -w "$config_dir" ]]; then
    generate_config=true
  else
    echo "Error: Config file ${CONFIG_FILE} does not exist and directory ${config_dir} is not writable." >&2
    exit 1
  fi
fi

if [[ "$generate_config" == true ]]; then
  echo "=== Set configuration from environment variables (${CONFIG_FILE})"
  : > "$CONFIG_FILE"
  for env_name in "${!MINIDLNA_@}"; do
    if [[ "$env_name" =~ ^MINIDLNA_MEDIA_DIR ]]; then
      minidlna_name='media_dir'
    else
      minidlna_name=$(printf '%s' "${env_name#MINIDLNA_}" | tr '[:upper:]' '[:lower:]')
    fi
    printf '%s=%s\n' "$minidlna_name" "${!env_name}" >> "$CONFIG_FILE"
  done
elif [[ "$has_user_minidlna_env" == true ]]; then
  echo "Config file ${CONFIG_FILE} is read-only; skipping environment variable generation" >&2
fi

# Ensure runtime directories exist
if [[ "$generate_config" == true ]]; then
  mkdir -p "$DATA_DIR" "$MINIDLNA_DB_DIR" "$MINIDLNA_LOG_DIR" "$pid_dir"
else
  [[ -d "$pid_dir" ]] || mkdir -p "$pid_dir"
  if [[ -w "$DATA_DIR" ]]; then
    mkdir -p "$MINIDLNA_DB_DIR" "$MINIDLNA_LOG_DIR"
  fi
fi

if [[ "$IS_ROOT" == true ]]; then
  echo '=== Set permissions'
  if [[ "$generate_config" == true ]]; then
    chown -R "${PUID}:${PGID}" "$DATA_DIR" "$MINIDLNA_DB_DIR" "$MINIDLNA_LOG_DIR"
  elif [[ -w "$DATA_DIR" ]]; then
    chown -R "${PUID}:${PGID}" "$DATA_DIR"
  fi
  if [[ "$pid_dir" != "$DATA_DIR" && -w "$pid_dir" ]]; then
    chown "${PUID}:${PGID}" "$pid_dir"
  fi
fi

echo '=== Generate scan/rebuild flags'
if [[ "$FORCE_SCAN" == true ]]; then
  set -- -r "$@"
fi
if [[ "$FORCE_REBUILD" == true ]]; then
  set -- -R "$@"
fi

echo '=== Start daemon'
if [[ "$IS_ROOT" == true ]]; then
  exec su-exec "${PUID}:${PGID}" /usr/sbin/minidlnad -f "$CONFIG_FILE" -P "$PIDFILE" -S "$@"
else
  exec /usr/sbin/minidlnad -f "$CONFIG_FILE" -P "$PIDFILE" -S "$@"
fi
