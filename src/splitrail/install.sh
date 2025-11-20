#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [ -f "${SCRIPT_DIR}/devcontainer-features.env" ]; then
    # shellcheck disable=SC1091
    . "${SCRIPT_DIR}/devcontainer-features.env"
fi

log_info() {
    echo "[splitrail] $*"
}

log_error() {
    echo "[splitrail] ERROR: $*" >&2
}

USERNAME="${_REMOTE_USER:-"automatic"}"
if [ "${USERNAME}" = "root" ] || [ "${USERNAME}" = "automatic" ]; then
    KNOWN_USERS=("vscode" "node" "codespace" "ubuntu")
    for user in "${KNOWN_USERS[@]}"; do
        if id -u "${user}" >/dev/null 2>&1; then
            USERNAME="${user}"
            break
        fi
    done
fi
if [ -z "${USERNAME}" ] || [ "${USERNAME}" = "automatic" ]; then
    USERNAME="root"
fi

ensure_packages() {
    if [ -f /usr/local/etc/vscode-dev-containers/common-debian.sh ]; then
        # shellcheck disable=SC1091
        . /usr/local/etc/vscode-dev-containers/common-debian.sh
        apt_get_update_if_needed
        check_packages curl ca-certificates grep coreutils tar
    else
        export DEBIAN_FRONTEND=noninteractive
        apt-get update
        apt-get install -y --no-install-recommends curl ca-certificates grep coreutils tar
    fi
}

ensure_packages

REPO="Piebald-AI/splitrail"
DEFAULT_VERSION="2.1.0"

get_latest_version() {
    local latest_tag
    latest_tag="$(curl -fsSL "https://api.github.com/repos/${REPO}/releases/latest" \
        | grep -m1 '"tag_name"' | sed -E 's/.*"tag_name": "v?([^"]+)".*/\1/')" || true
    if [ -n "${latest_tag}" ]; then
        echo "${latest_tag}"
    fi
}

VERSION="${VERSION:-""}"
if [ -z "${VERSION}" ] || [ "${VERSION}" = "latest" ]; then
    log_info "Discovering latest Splitrail release from GitHub"
    VERSION="$(get_latest_version)"
fi

if [ -z "${VERSION}" ]; then
    log_info "Falling back to default release ${DEFAULT_VERSION}"
    VERSION="${DEFAULT_VERSION}"
fi

TAG="v${VERSION#v}"
VERSION_NO_PREFIX="${VERSION#v}"

ARCH="$(uname -m)"
case "${ARCH}" in
    x86_64|amd64)
        TARGET_TRIPLE="x86_64-unknown-linux-gnu"
        DEB_ARCH="musl-linux-amd64"
        ;;
    *)
        log_error "Unsupported architecture: ${ARCH}. Splitrail releases are currently provided for x86_64 only."
        exit 1
        ;;
esac

TAR_NAME="splitrail-${TAG}-${TARGET_TRIPLE}.tar.gz"
TAR_URL="https://github.com/${REPO}/releases/download/${TAG}/${TAR_NAME}"
DEB_NAME="splitrail-musl_${VERSION_NO_PREFIX}_${DEB_ARCH}.deb"
DEB_URL="https://github.com/${REPO}/releases/download/${TAG}/${DEB_NAME}"

WORK_DIR="$(mktemp -d)"
trap 'rm -rf "${WORK_DIR}"' EXIT

install_from_tarball() {
    local tar_path="${WORK_DIR}/${TAR_NAME}"
    log_info "Downloading tarball ${TAR_URL}"
    if ! curl -fsSL -o "${tar_path}" "${TAR_URL}"; then
        return 1
    fi

    log_info "Extracting Splitrail tarball"
    tar -xzf "${tar_path}" -C "${WORK_DIR}"

    local binary_path
    binary_path="$(find "${WORK_DIR}" -type f -name "splitrail" | head -n 1)"
    if [ -z "${binary_path}" ]; then
        log_error "Splitrail binary not found in tarball contents."
        return 1
    fi

    install -m 0755 "${binary_path}" /usr/local/bin/splitrail
    return 0
}

install_from_deb() {
    local deb_path="${WORK_DIR}/${DEB_NAME}"
    log_info "Downloading .deb package ${DEB_URL}"
    curl -fsSL -o "${deb_path}" "${DEB_URL}"
    dpkg -i "${deb_path}"
}

if ! install_from_tarball; then
    log_info "Falling back to .deb install"
    install_from_deb
fi

if ! command -v splitrail >/dev/null 2>&1; then
    log_error "Splitrail installation did not produce a runnable binary on PATH."
    exit 1
fi

log_info "Splitrail installation complete."
