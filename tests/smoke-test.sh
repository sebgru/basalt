#!/usr/bin/env bash
set -euo pipefail
image="${1:-basalt:test}"
docker image inspect "${image}" >/dev/null
docker run --rm --entrypoint basalt "${image}" --version
docker run --rm --entrypoint basalt "${image}" config check /etc/basalt/config.json
[ "$(docker run --rm --entrypoint id "${image}" -u)" = 1000 ]
if docker run --rm --read-only --tmpfs /tmp "${image}"; then
    echo 'Server accepted missing key' >&2
    exit 1
fi
"$(dirname "${BASH_SOURCE[0]}")/download-test.sh"
echo 'Image smoke tests passed'
