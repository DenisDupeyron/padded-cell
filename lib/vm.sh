#!/usr/bin/env bash
# lib/vm.sh — provider start-only lifecycle (colima / podman-machine / Docker Desktop).
# Source this file; do not execute directly.

[ -n "${_PC_VM_SH:-}" ] && return 0
_PC_VM_SH=1

# shellcheck source=lib/runtime.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/runtime.sh"

# pc_ensure_vm <flavor>
#   Starts an installed-but-stopped provider.
#   NEVER creates or configures a provider; start-only.
pc_ensure_vm() {
    local flavor="${1:?pc_ensure_vm requires a flavor argument}"
    local colima_out machine_out os i

    case "${flavor}" in
        docker)
            pc_runtime_ready "${flavor}" && return 0
            pc_die "docker daemon is not running; start it with your system service manager (e.g. sudo systemctl start docker)"
            ;;

        podman)
            pc_runtime_ready "${flavor}" && return 0
            pc_die "podman daemon is not running; start it with your system service manager (e.g. sudo systemctl start podman)"
            ;;

        colima)
            os="$(pc_os)"
            [ "${os}" = "macos" ] || pc_die "colima is a macOS-only provider"
            pc_have colima || pc_die "colima is not installed; create and start it once (see README), then re-run; padded-cell never installs or configures it"
            if colima_out="$(colima status -p "${COLIMA_PROFILE}" 2>&1)"; then
                return 0
            fi
            if echo "${colima_out}" | grep -qi "stopped"; then
                pc_info "starting colima profile '${COLIMA_PROFILE}'"
                colima start -p "${COLIMA_PROFILE}" || pc_die "colima start failed for profile '${COLIMA_PROFILE}'"
                return 0
            fi
            pc_die "colima profile '${COLIMA_PROFILE}' does not exist; create it once (e.g. colima start -p ${COLIMA_PROFILE} --cpu 4 --memory 8 --vm-type=vz --mount-type=virtiofs), then re-run; padded-cell never creates or configures it"
            ;;

        podman-machine)
            os="$(pc_os)"
            [ "${os}" = "macos" ] || pc_die "podman-machine is a macOS-only provider"
            pc_have podman || pc_die "podman is not installed; padded-cell never installs software"
            if ! machine_out="$(podman machine inspect "${PODMAN_MACHINE}" 2>/dev/null)"; then
                pc_die "podman machine '${PODMAN_MACHINE}' does not exist; create it once (e.g. podman machine init ${PODMAN_MACHINE}), then re-run; padded-cell never creates or configures it"
            fi
            if echo "${machine_out}" | grep -q '"State".*"running"'; then
                return 0
            fi
            pc_info "starting podman machine '${PODMAN_MACHINE}'"
            podman machine start "${PODMAN_MACHINE}" || pc_die "podman machine start failed for '${PODMAN_MACHINE}'"
            return 0
            ;;

        docker-desktop)
            pc_runtime_ready "${flavor}" && return 0
            os="$(pc_os)"
            if [ "${os}" = "macos" ]; then
                if [ ! -d "/Applications/Docker.app" ]; then
                    pc_die "Docker Desktop is not installed; padded-cell never installs software"
                fi
                pc_info "starting Docker Desktop"
                open -a Docker
            elif [ "${os}" = "linux" ]; then
                pc_info "starting Docker Desktop"
                systemctl --user start docker-desktop 2>/dev/null || docker desktop start 2>/dev/null || true
            else
                pc_die "Docker Desktop is not installed; padded-cell never installs software"
            fi
            i=0
            while [ "${i}" -lt 30 ]; do
                sleep 1
                i=$((i + 1))
                pc_runtime_ready "${flavor}" && return 0
            done
            pc_die "Docker Desktop did not become ready within 30 seconds"
            ;;

        *)
            pc_die "pc_ensure_vm: unknown flavor '${flavor}'"
            ;;
    esac
}
