#!/usr/bin/env bash
# lib/common.sh — shared helper library for padded-cell
# Source this file; do not execute directly.

[ -n "${_PC_COMMON_SH:-}" ] && return 0
_PC_COMMON_SH=1

pc_die() {
    echo "padded-cell: error: ${1}" >&2
    exit 1
}

pc_warn() {
    echo "padded-cell: warn: ${1}" >&2
}

pc_info() {
    echo "padded-cell: ${1}" >&2
}

pc_os() {
    local uname_s
    uname_s="$(uname -s)"
    case "${uname_s}" in
        Darwin) echo "macos" ;;
        Linux)  echo "linux" ;;
        *)      pc_die "unsupported OS: ${uname_s}" ;;
    esac
}

pc_resolve_self() {
    local target="${1}"
    local dir resolved_dir
    while [ -L "${target}" ]; do
        dir="$(cd "$(dirname "${target}")" && pwd)"
        target="$(readlink "${target}")"
        case "${target}" in
            /*) ;;
            *) target="${dir}/${target}" ;;
        esac
    done
    resolved_dir="$(cd "$(dirname "${target}")" && pwd)" || pc_die "cannot resolve directory of ${target}"
    printf '%s/%s\n' "${resolved_dir}" "$(basename "${target}")"
}

pc_repo_dir() {
    # REPO_DIR is exported by the entrypoint before sourcing this library.
    echo "${REPO_DIR:?padded-cell: REPO_DIR not set; invoke via the padded-cell entrypoint}"
}

pc_have() {
    command -v "${1}" > /dev/null 2>&1
}
