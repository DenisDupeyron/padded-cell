#!/usr/bin/env bash
# lib/build.sh — build subcommand for padded-cell
# Source this file; do not execute directly.

[ -n "${_PC_BUILD_SH:-}" ] && return 0; _PC_BUILD_SH=1

# shellcheck source=lib/config.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/config.sh"
# shellcheck source=lib/runtime.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/runtime.sh"
# shellcheck source=lib/vm.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/vm.sh"

pc_cmd_build() {
    pc_load_config
    pc_require_nonroot

    local flavor cli repo packages
    flavor="$(pc_detect_runtime)"
    cli="$(pc_cli "${flavor}")"
    pc_ensure_vm "${flavor}"

    # Check daemon is reachable after ensure_vm
    if ! pc_runtime_ready "${flavor}"; then
        pc_die "runtime '${flavor}' is not ready; check that your container daemon is running"
    fi

    repo="$(pc_repo_dir)"
    packages="$(pc_packages_str)"

    # Build args as array to preserve quoting
    local -a build_args
    build_args=(
        build
        -t "${IMAGE}:latest"
        --build-arg "DEBIAN_SUITE=${DEBIAN_SUITE}"
        --build-arg "USERNAME=${USERNAME}"
        --build-arg "UID=${uid}"
        --build-arg "GID=${gid}"
        --build-arg "TZ=${TZ}"
        --build-arg "LOCALE=${LOCALE}"
        --build-arg "PACKAGES=${packages}"
    )

    # Append any extra build args (split by words)
    if [ -n "${EXTRA_BUILD_ARGS:-}" ]; then
        local -a extra
        read -ra extra <<< "${EXTRA_BUILD_ARGS}"
        build_args+=("${extra[@]}")
    fi

    build_args+=("${repo}")  # build context = repo dir

    pc_info "building ${IMAGE}:latest via ${flavor}"
    "${cli}" "${build_args[@]}"
    pc_info "built ${IMAGE}:latest"
}
