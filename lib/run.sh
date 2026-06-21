#!/usr/bin/env bash
# lib/run.sh — run subcommand for padded-cell
# Source this file; do not execute directly.

[ -n "${_PC_RUN_SH:-}" ] && return 0; _PC_RUN_SH=1

# shellcheck source=lib/mount.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/mount.sh"
# shellcheck source=lib/config.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/config.sh"
# shellcheck source=lib/runtime.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/runtime.sh"
# shellcheck source=lib/vm.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/vm.sh"
# shellcheck source=lib/home.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/home.sh"

# pc_cmd_run [cmd...]
#   Runs the per-directory container, reusing it if it already exists.
#   The container is NOT auto-removed on exit; add --rm via EXTRA_RUN_ARGS for
#   ephemeral behavior. Never auto-builds the image.
pc_cmd_run() {
    pc_load_config
    pc_require_nonroot

    # shellcheck disable=SC2034
    PC_START_DIR="${PWD}"

    local flavor cli image_ref name
    flavor="$(pc_detect_runtime)"
    cli="$(pc_cli "${flavor}")"
    image_ref="$(pc_image_ref)"
    pc_ensure_vm "${flavor}"

    if ! pc_runtime_ready "${flavor}"; then
        pc_die "runtime '${flavor}' is not ready"
    fi

    # Verify image exists — NEVER auto-build
    if ! "${cli}" image inspect "${image_ref}" > /dev/null 2>&1; then
        pc_die "image ${image_ref} not found; run: padded-cell build"
    fi

    # Build create-time run arguments; also sets _pc_container_name
    pc_run_base_args "${flavor}" || pc_die "could not assemble container run arguments"
    name="${_pc_container_name}"

    # Reuse the per-directory container if it exists; otherwise create it.
    if "${cli}" container inspect "${name}" > /dev/null 2>&1; then
        local running
        running="$("${cli}" container inspect -f '{{.State.Running}}' "${name}" 2>/dev/null || true)"
        if [ "${running}" = "true" ]; then
            # Live container: open another shell (or run the given command) in it.
            if [ "$#" -eq 0 ]; then set -- bash -l; fi
            exec "${cli}" exec -it -w "/home/${USERNAME}" "${name}" "${@}"
        fi
        # Stopped container: resume its original session. Docker cannot swap a
        # stopped container's command, so a command passed here is ignored.
        if [ "$#" -gt 0 ]; then
            pc_warn "reusing stopped container '${name}'; it resumes its original command and ignores the command you passed (run '${cli} rm ${name}' to recreate it)"
        fi
        exec "${cli}" start -ai "${name}"
    fi

    # exec replaces the shell; the container persists after exit (no --rm)
    exec "${cli}" run "${_pc_run_args[@]}" "${image_ref}" "${@}"
}
