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
#   Starts the padded-cell container. If cmd is given, runs it instead of the
#   image's default CMD. Never auto-builds the image.
pc_cmd_run() {
    pc_load_config
    pc_require_nonroot

    # shellcheck disable=SC2034
    PC_START_DIR="${PWD}"

    local flavor cli image_ref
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

    # Build run arguments — populates _pc_run_args global
    pc_run_base_args "${flavor}" || pc_die "could not assemble container run arguments"

    # exec replaces the shell; --rm is already in _pc_run_args from pc_run_base_args
    exec "${cli}" run "${_pc_run_args[@]}" "${image_ref}" "${@}"
}
