#!/usr/bin/env bash
# lib/mount.sh — bind-mount spec builder with userns/SELinux awareness.
# Source this file; do not execute directly.

[ -n "${_PC_MOUNT_SH:-}" ] && return 0
_PC_MOUNT_SH=1

# shellcheck source=lib/common.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

# pc_mount_label <flavor>
# On Linux when selinuxenabled exists and exits 0: echo ":Z"
# Otherwise: echo ""
# Never :Z on macOS.
pc_mount_label() {
    if [ "$(pc_os)" = "linux" ] && pc_have selinuxenabled && selinuxenabled; then
        echo ":Z"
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

# pc_home_mount <host_home> <username> <flavor>
# Creates host_home if absent, then echoes the -v bind-mount spec.
pc_home_mount() {
    local host_home="${1:?pc_home_mount requires host_home}"
    local username="${2:?pc_home_mount requires username}"
    local flavor="${3:?pc_home_mount requires flavor}"
    if [ ! -d "${host_home}" ]; then
        mkdir -p "${host_home}" || pc_die "could not create host home: ${host_home}"
        pc_info "created host home: ${host_home}"
    fi
    echo "${host_home}:/home/${username}$(pc_mount_label "${flavor}")"
}

# pc_extra_mounts_args <flavor>
# Iterates EXTRA_MOUNTS (host:container pairs), validates each host path exists,
# and prints each as a bind-mount spec. Emits nothing if EXTRA_MOUNTS is empty.
pc_extra_mounts_args() {
    local flavor="${1:?pc_extra_mounts_args requires a flavor argument}"
    # shellcheck disable=SC2154,SC2153
    if [ "${#EXTRA_MOUNTS[@]}" -gt 0 ]; then
        local entry host_part container_part
        for entry in "${EXTRA_MOUNTS[@]}"; do
            host_part="${entry%%:*}"
            container_part="${entry#*:}"
            if [ ! -e "${host_part}" ]; then
                pc_die "extra mount host path not found: ${host_part}"
            fi
            echo "${host_part}:${container_part}$(pc_mount_label "${flavor}")"
        done
    fi
}

# pc_run_base_args <flavor>
# Populates global array _pc_run_args with complete docker/podman run arguments.
# Callers use: "${_pc_run_args[@]}"
pc_run_base_args() {
    local flavor="${1:?pc_run_base_args requires a flavor argument}"

    _pc_run_args=()

    # shellcheck disable=SC2154
    _pc_run_args+=(--rm -it --hostname "${CONTAINER_HOSTNAME}")

    local home_mount
    # shellcheck disable=SC2154,SC2153
    home_mount="$(pc_home_mount "${HOST_HOME}" "${USERNAME}" "${flavor}")" || return 1
    _pc_run_args+=(-v "${home_mount}")

    local extra_mounts extra_line
    extra_mounts="$(pc_extra_mounts_args "${flavor}")" || return 1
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
    if [ -n "${EXTRA_RUN_ARGS:-}" ]; then
        local -a extra_args
        read -ra extra_args <<< "${EXTRA_RUN_ARGS}"
        local _era_tok
        for _era_tok in "${extra_args[@]}"; do
            case "${_era_tok}" in
                --rm|--rm=*|--restart|--restart=*)
                    pc_die "EXTRA_RUN_ARGS must not override the ephemeral container contract (found: ${_era_tok}); --rm is fixed"
                    ;;
            esac
        done
        _pc_run_args+=("${extra_args[@]}")
    fi
}
