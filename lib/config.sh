#!/usr/bin/env bash
# lib/config.sh — configuration defaults and loader for padded-cell
# Source this file; do not execute directly.

[ -n "${_PC_CONFIG_SH:-}" ] && return 0
_PC_CONFIG_SH=1

PC_CONFIG="${HOME}/.config/padded-cell.conf"

pc_load_config() {
    # shellcheck disable=SC2034
    USERNAME="$(id -un)"
    # shellcheck disable=SC2034
    UID_OVERRIDE=""
    # shellcheck disable=SC2034
    GID_OVERRIDE=""
    # shellcheck disable=SC2034
    LOCALE="C.UTF-8"
    TZ="America/Denver"
    # shellcheck disable=SC2034
    DEBIAN_SUITE="testing"
    # shellcheck disable=SC2034
    IMAGE="padded-cell"
    # shellcheck disable=SC2034
    CONTAINER_HOSTNAME="padded-cell"
    # shellcheck disable=SC2034
    HOST_HOME="${HOME}/padded-cell-home"
    # shellcheck disable=SC2034
    RUNTIME=""
    # shellcheck disable=SC2034
    COLIMA_PROFILE="default"
    # shellcheck disable=SC2034
    PODMAN_MACHINE="podman-machine-default"
    # shellcheck disable=SC2034
    PACKAGES=(neovim tmuxp git curl wget ripgrep fd-find build-essential nodejs npm python3 unzip)
    # shellcheck disable=SC2034
    EXTRA_MOUNTS=()
    # shellcheck disable=SC2034
    EXTRA_BUILD_ARGS=""
    # shellcheck disable=SC2034
    EXTRA_RUN_ARGS=""

    if [ -f "${PC_CONFIG}" ]; then
        # shellcheck source=/dev/null
        . "${PC_CONFIG}"
    fi

    uid="${UID_OVERRIDE:-$(id -u)}"
    # shellcheck disable=SC2034
    gid="${GID_OVERRIDE:-$(id -g)}"
}

pc_require_nonroot() {
    if [ "${uid}" -eq 0 ]; then
        pc_die "running as root is not supported"
    fi
}

pc_packages_str() {
    echo "${PACKAGES[*]}"
}

pc_config_path() {
    echo "${PC_CONFIG}"
}
