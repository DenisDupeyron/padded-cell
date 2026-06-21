#!/usr/bin/env bash
# lib/runtime.sh — runtime flavor detection and CLI abstraction.
# Source this file; do not execute directly.

[ -n "${_PC_RUNTIME_SH:-}" ] && return 0
_PC_RUNTIME_SH=1

# shellcheck source=lib/common.sh disable=SC1091
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

# _PC_VALID_RUNTIMES — canonical flavor set
_PC_VALID_RUNTIMES="docker-desktop|colima|docker|podman|podman-machine"

# pc_detect_runtime
#   Echoes the runtime flavor string.
#   If RUNTIME is set, validates and echoes it.
#   Otherwise auto-detects with precedence docker > podman.
#   Honors DOCKER_HOST / DOCKER_CONTEXT: skips context refinement, returns "docker".
pc_detect_runtime() {
    if [ -n "${RUNTIME:-}" ]; then
        case "${RUNTIME}" in
            docker-desktop|colima|docker|podman|podman-machine)
                echo "${RUNTIME}"
                return 0
                ;;
            *)
                pc_die "RUNTIME='${RUNTIME}' is invalid; must be one of: ${_PC_VALID_RUNTIMES}"
                ;;
        esac
    fi

    local os
    os="$(pc_os)"

    if pc_have docker; then
        # If caller already set DOCKER_HOST or DOCKER_CONTEXT, honour it as-is.
        if [ -n "${DOCKER_HOST:-}" ] || [ -n "${DOCKER_CONTEXT:-}" ]; then
            echo "docker"
            return 0
        fi

        if [ "${os}" = "macos" ]; then
            local ctx
            ctx="$(docker context show 2>/dev/null || true)"
            case "${ctx}" in
                colima*)
                    echo "colima"
                    return 0
                    ;;
                desktop-linux)
                    echo "docker-desktop"
                    return 0
                    ;;
                default)
                    if [ -d "/Applications/Docker.app" ]; then
                        echo "docker-desktop"
                        return 0
                    fi
                    ;;
            esac
            # Native docker cannot work on macOS, so a docker CLI with no usable
            # context means prefer an installed podman machine, else assume Docker
            # Desktop (which yields a clear macOS install-guidance error if absent).
            if pc_have podman; then
                echo "podman-machine"
            else
                echo "docker-desktop"
            fi
            return 0
        fi

        # Linux with docker
        echo "docker"
        return 0
    fi

    if pc_have podman; then
        if [ "${os}" = "macos" ]; then
            echo "podman-machine"
        else
            echo "podman"
        fi
        return 0
    fi

    pc_die "no container runtime found (docker or podman); padded-cell never installs software"
}

# pc_cli <flavor>
#   Echoes "podman" for podman/podman-machine; "docker" for all other flavors.
pc_cli() {
    local flavor="${1:?pc_cli requires a flavor argument}"
    case "${flavor}" in
        podman|podman-machine)
            echo "podman"
            ;;
        *)
            echo "docker"
            ;;
    esac
}

# pc_runtime_ready <flavor>
#   Returns 0 if the runtime daemon responds, non-zero otherwise.
#   Uses a 5-second timeout when the timeout(1) command is available.
pc_runtime_ready() {
    local flavor="${1:?pc_runtime_ready requires a flavor argument}"
    local cli
    cli="$(pc_cli "${flavor}")"

    if command -v timeout > /dev/null 2>&1; then
        timeout 5 "${cli}" info > /dev/null 2>&1
    else
        "${cli}" info > /dev/null 2>&1
    fi
}
