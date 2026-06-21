#!/usr/bin/env bash
# lib/mount.sh — bind-mount spec builder with userns/SELinux awareness.
# Source this file; do not execute directly.

[ -n "${_PC_MOUNT_SH:-}" ] && return 0
_PC_MOUNT_SH=1

# shellcheck source=lib/common.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"
# shellcheck source=lib/home.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/home.sh"

# pc_mount_label
# On Linux when selinuxenabled exists and exits 0: echo ":z"
# Otherwise: echo ""
# Never relabels on macOS. Uses :z (shared) rather than :Z (private) so the
# mounted host paths stay accessible to the host and other containers.
pc_mount_label() {
    local os
    os="$(pc_os)"
    if [ "${os}" = "linux" ] && pc_have selinuxenabled && selinuxenabled; then
        echo ":z"
    else
        echo ""
    fi
}

# pc_userns_args <flavor>
# For podman/podman-machine: query rootless status.
# If rootless: echo "--userns=keep-id"
# For docker flavors or non-rootless podman: echo ""
pc_userns_args() {
    local flavor="${1:?pc_userns_args requires a flavor argument}"
    case "${flavor}" in
        podman|podman-machine)
            local rootless
            rootless="$(podman info --format '{{.Host.Security.Rootless}}' 2>/dev/null || true)"
            if [ "${rootless}" = "true" ]; then
                echo "--userns=keep-id"
            else
                echo ""
            fi
            ;;
        *)
            echo ""
            ;;
    esac
}

# pc_extra_mounts_args
# Iterates EXTRA_MOUNTS (host:container pairs), validates each entry, and prints
# each as a bind-mount spec. Emits nothing if EXTRA_MOUNTS is empty.
pc_extra_mounts_args() {
    # shellcheck disable=SC2154,SC2153
    if [ "${#EXTRA_MOUNTS[@]}" -gt 0 ]; then
        local entry host_part container_part
        for entry in "${EXTRA_MOUNTS[@]}"; do
            case "${entry}" in
                *$'\t'*|*$'\n'*) pc_die "extra mount contains a tab or newline, which is unsupported: ${entry}" ;;
                *:*) ;;
                *) pc_die "extra mount must be HOST:CONTAINER (missing ':'): ${entry}" ;;
            esac
            host_part="${entry%%:*}"
            container_part="${entry#*:}"
            if [ ! -e "${host_part}" ]; then
                pc_die "extra mount host path not found: ${host_part}"
            fi
            echo "${host_part}:${container_part}$(pc_mount_label)"
        done
    fi
}

# pc_run_base_args <flavor>
# Populates global array _pc_run_args with complete docker/podman run arguments.
# Callers use: "${_pc_run_args[@]}"
pc_run_base_args() {
    local flavor="${1:?pc_run_base_args requires a flavor argument}"

    _pc_run_args=()

    local start_dir home_name home_dir base label
    start_dir="${PC_START_DIR:-${PWD}}"
    home_name="$(pc_resolve_home "${start_dir}")" || return 1
    home_dir="$(pc_state_dir)/${home_name}"
    base="$(basename "${start_dir}")"
    label="$(pc_mount_label)"

    _pc_run_args+=(--rm -it --name "${home_name}" --hostname "${home_name}")

    # shellcheck disable=SC2154
    _pc_run_args+=(-v "${home_dir}:/home/${USERNAME}${label}")
    _pc_run_args+=(-v "${start_dir}:/home/${USERNAME}/${base}${label}")

    local extra_mounts extra_line
    extra_mounts="$(pc_extra_mounts_args)" || return 1
    while IFS= read -r extra_line; do
        [ -z "${extra_line}" ] && continue
        _pc_run_args+=(-v "${extra_line}")
    done <<< "${extra_mounts}"

    # shellcheck disable=SC2154
    _pc_run_args+=(-w "/home/${USERNAME}")

    local userns_arg
    userns_arg="$(pc_userns_args "${flavor}")"
    if [ -n "${userns_arg}" ]; then
        local -a userns_parts
        read -ra userns_parts <<< "${userns_arg}"
        _pc_run_args+=("${userns_parts[@]}")
    fi

    # shellcheck disable=SC2154
    if [ "${#EXTRA_RUN_ARGS[@]}" -gt 0 ]; then
        local _era_tok
        for _era_tok in "${EXTRA_RUN_ARGS[@]}"; do
            case "${_era_tok}" in
                --rm|--rm=*|--restart|--restart=*)
                    pc_die "EXTRA_RUN_ARGS must not override the ephemeral container contract (found: ${_era_tok}); --rm is fixed"
                    ;;
            esac
        done
        _pc_run_args+=("${EXTRA_RUN_ARGS[@]}")
    fi
}
