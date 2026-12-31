#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."
# shellcheck source=scripts/download-model.sh
source scripts/download-model.sh
tmp="$(mktemp -d)"
trap 'rm -rf "${tmp}"' EXIT
printf 'small fake model\n' >"${tmp}/source"
size="$(wc -c <"${tmp}/source" | tr -d ' ')"
hash="$(sha256sum "${tmp}/source" | cut -d ' ' -f 1)"
fetch_verified "file://${tmp}/source" "${tmp}/model" "${size}" "${hash}"
rm "${tmp}/source"
fetch_verified 'file:///does-not-exist' "${tmp}/model" "${size}" "${hash}"
mv "${tmp}/model" "${tmp}/model.partial"
fetch_verified 'file:///does-not-exist' "${tmp}/model" "${size}" "${hash}"
[ -f "${tmp}/model" ] && [ ! -e "${tmp}/model.partial" ]
printf 'bad' >"${tmp}/bad.partial"
if verify "${tmp}/bad.partial" "${size}" "${hash}"; then
    echo 'Corrupt file accepted' >&2
    exit 1
fi
if fetch_verified 'file:///does-not-exist' "${tmp}/model" 1 "${hash}"; then
    echo 'Incorrect existing file accepted' >&2
    exit 1
fi
echo 'Download verification tests passed'
