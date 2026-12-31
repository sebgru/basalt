#!/usr/bin/env bash
# Install the pinned lint/format tools used by CI and the dev container.
# Run as a normal user; sudo is only used to write binaries into PREFIX.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/tool-versions.env
source "${script_dir}/tool-versions.env"

prefix="${PREFIX:-/usr/local/bin}"
tmp_dir="$(mktemp -d)"
trap 'rm -rf "${tmp_dir}"' EXIT

run_privileged() {
    if [ -w "${prefix}" ] || { [ ! -e "${prefix}" ] && [ -w "$(dirname "${prefix}")" ]; }; then
        "$@"
    else
        sudo "$@"
    fi
}

case "$(uname -m)" in
x86_64 | amd64)
    hadolint_arch="x86_64"
    shellcheck_arch="x86_64"
    shfmt_arch="amd64"
    actionlint_arch="amd64"
    ;;
aarch64 | arm64)
    hadolint_arch="arm64"
    shellcheck_arch="aarch64"
    shfmt_arch="arm64"
    actionlint_arch="arm64"
    ;;
*)
    echo "Unsupported architecture: $(uname -m)" >&2
    exit 1
    ;;
esac

echo "→ Installing lint tools (hadolint ${HADOLINT_VERSION}, shellcheck ${SHELLCHECK_VERSION}, shfmt ${SHFMT_VERSION}, actionlint ${ACTIONLINT_VERSION}, yamllint ${YAMLLINT_VERSION})…"

run_privileged mkdir -p "${prefix}"

curl -fsSL -o "${tmp_dir}/hadolint" \
    "https://github.com/hadolint/hadolint/releases/download/v${HADOLINT_VERSION}/hadolint-linux-${hadolint_arch}"
run_privileged install -m 0755 "${tmp_dir}/hadolint" "${prefix}/hadolint"

curl -fsSL \
    "https://github.com/koalaman/shellcheck/releases/download/v${SHELLCHECK_VERSION}/shellcheck-v${SHELLCHECK_VERSION}.linux.${shellcheck_arch}.tar.xz" |
    tar -xJ -C "${tmp_dir}"
run_privileged install -m 0755 "${tmp_dir}/shellcheck-v${SHELLCHECK_VERSION}/shellcheck" "${prefix}/shellcheck"

curl -fsSL -o "${tmp_dir}/shfmt" \
    "https://github.com/mvdan/sh/releases/download/v${SHFMT_VERSION}/shfmt_v${SHFMT_VERSION}_linux_${shfmt_arch}"
run_privileged install -m 0755 "${tmp_dir}/shfmt" "${prefix}/shfmt"

curl -fsSL \
    "https://github.com/rhysd/actionlint/releases/download/v${ACTIONLINT_VERSION}/actionlint_${ACTIONLINT_VERSION}_linux_${actionlint_arch}.tar.gz" |
    tar -xz -C "${tmp_dir}" actionlint
run_privileged install -m 0755 "${tmp_dir}/actionlint" "${prefix}/actionlint"

python3 -m pip install --user --quiet "yamllint==${YAMLLINT_VERSION}"
user_bin="$(python3 -c 'import sysconfig; print(sysconfig.get_path("scripts", "posix_user"))')"
run_privileged ln -sf "${user_bin}/yamllint" "${prefix}/yamllint"

echo "✅ Lint tools installed in ${prefix}"
