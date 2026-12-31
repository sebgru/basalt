#!/usr/bin/env bash
# Internet is required here, not by the model-serving container.
set -euo pipefail
verify() {
    local file="$1" size="$2" hash="$3"
    [ -f "${file}" ] && [ "$(wc -c <"${file}" | tr -d ' ')" = "${size}" ] &&
        [ "$(sha256sum "${file}" | cut -d ' ' -f 1)" = "${hash}" ]
}
fetch_verified() {
    local url="$1" dest="$2" size="$3" hash="$4" partial="${2}.partial"
    if verify "${dest}" "${size}" "${hash}"; then
        echo "Already verified: ${dest}"
        return 0
    fi
    if [ -e "${dest}" ]; then
        echo "Destination exists but failed verification; move it aside first: ${dest}" >&2
        return 1
    fi
    # A complete partial file only needs the rename; resuming it would fail.
    if ! verify "${partial}" "${size}" "${hash}"; then
        curl --fail --location --retry 5 --continue-at - --output "${partial}" "${url}"
    fi
    verify "${partial}" "${size}" "${hash}" || {
        echo "Verification failed: ${partial}" >&2; return 1
    }
    mv -n "${partial}" "${dest}"
    verify "${dest}" "${size}" "${hash}"
}
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    dir="${1:-./models}"
    mkdir -p "${dir}"
    fetch_verified \
        'https://huggingface.co/jesdga/Qwen4-35B-A3B-Basalt/resolve/e986e975935d96b01f491dd9f9bf4ca9dce112d5/Qwen4-35B-A3B-NVFP4.basalt' \
        "${dir}/Qwen4-35B-A3B-NVFP4.basalt" 34384266513 \
        09bc931b1a7b8e2544fcc2b9d8c567f72e778fd4b4cbad0d7c21f7a74e3d07c0
fi
