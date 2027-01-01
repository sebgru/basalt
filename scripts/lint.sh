#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
hadolint Dockerfile
shellcheck -x scripts/*.sh tests/*.sh
shfmt -d -i 4 scripts/*.sh tests/*.sh
actionlint
yamllint -c .yamllint.yml .
python3 -m json.tool config.json >/dev/null
./tests/download-test.sh
