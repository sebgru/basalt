#!/usr/bin/env bash
set -euo pipefail
if [ "${1:-serve}" != serve ]; then
    exec "$@"
fi
shift || true
key_file="${BASALT_KEY_FILE:-/run/secrets/basalt_api_key}"
if [ ! -r "${key_file}" ] || [ ! -s "${key_file}" ] || [ -z "$(tr -d '[:space:]' <"${key_file}")" ]; then
    echo "A readable, nonempty API key file is required." >&2
    exit 1
fi
exec basalt serve --config "${BASALT_CONFIG:-/etc/basalt/config.json}" --api-key-file "${key_file}" "$@"
