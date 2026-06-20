#!/usr/bin/env bash
# lib/install.sh — install subcommand
# Source this file; do not execute directly.

[ -n "${_PC_INSTALL_SH:-}" ] && return 0
_PC_INSTALL_SH=1

# shellcheck source=lib/common.sh disable=SC1091
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"
# shellcheck source=lib/config.sh disable=SC1091
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/config.sh"

# pc_cmd_install
#   Installs padded-cell into the user's environment:
#   - symlinks the entrypoint into ~/.local/bin/
#   - adds ~/.local/bin to PATH in the user's rc file (idempotent)
#   - bootstraps ~/.config/padded-cell.conf from the example (if absent)
pc_cmd_install() {
    # shellcheck disable=SC2154
    local entrypoint
    entrypoint="$(pc_resolve_self "${REPO_DIR}/padded-cell")"
    local shell_name reload_hint=""
    shell_name="$(basename "${SHELL:-}")"

    # Step 1: verify entrypoint exists
    if [ ! -f "${entrypoint}" ]; then
        pc_die "entrypoint not found: ${entrypoint}"
    fi

    # Step 2: create ~/.local/bin if absent
    mkdir -p "${HOME}/.local/bin"

    # Step 3: create or update symlink
    local link="${HOME}/.local/bin/padded-cell"
    if [ -L "${link}" ]; then
        ln -sf "${entrypoint}" "${link}"
        pc_info "updated symlink: ${link} -> ${entrypoint}"
    elif [ -e "${link}" ]; then
        pc_die "refusing to overwrite non-symlink at ${link}"
    else
        ln -s "${entrypoint}" "${link}"
        pc_info "created symlink: ${link} -> ${entrypoint}"
    fi

    # Step 4: add ~/.local/bin to PATH (shell-specific, guarded, idempotent)
    case ":${PATH}:" in
        *":${HOME}/.local/bin:"*)
            : # already in PATH; skip rc edits
            ;;
        *)
            local rc_file=""
            case "${shell_name}" in
                zsh)
                    rc_file="${HOME}/.zshrc"
                    ;;
                bash)
                    rc_file="${HOME}/.bashrc"
                    ;;
                fish)
                    local fish_conf_dir="${HOME}/.config/fish/conf.d"
                    mkdir -p "${fish_conf_dir}"
                    local fish_file="${fish_conf_dir}/padded-cell.fish"
                    if [ ! -f "${fish_file}" ]; then
                        printf 'fish_add_path "%s/.local/bin"\n' "${HOME}" > "${fish_file}"
                        pc_info "created ${fish_file}"
                    fi
                    rc_file=""
                    reload_hint="Restart your shell to pick up the new PATH."
                    ;;
                *)
                    pc_warn "unknown shell '${shell_name}'; add ~/.local/bin to PATH manually:"
                    # shellcheck disable=SC2016
                    printf '  export PATH="${HOME}/.local/bin:${PATH}"\n' >&2
                    rc_file=""
                    reload_hint="Restart your shell to pick up the new PATH."
                    ;;
            esac
            if [ -n "${rc_file}" ]; then
                if grep -qF '# padded-cell PATH' "${rc_file}" 2>/dev/null; then
                    : # sentinel already present; skip
                else
                    {
                        printf '\n# padded-cell PATH\n'
                        # shellcheck disable=SC2016
                        printf 'export PATH="${HOME}/.local/bin:${PATH}"\n'
                    } >> "${rc_file}"
                    pc_info "appended PATH block to ${rc_file}"
                fi
                reload_hint="Reload your shell:  source ${rc_file}  (or restart your terminal)."
            fi
            ;;
    esac

    # Step 5: bootstrap config
    local conf
    conf="$(pc_config_path)"
    local example="${REPO_DIR}/padded-cell.conf.example"
    if [ ! -f "${conf}" ]; then
        mkdir -p "${HOME}/.config"
        if [ ! -f "${example}" ]; then
            pc_die "example config not found: ${example}"
        fi
        cp "${example}" "${conf}"
        pc_info "created config: ${conf}"
    else
        pc_info "config already exists: ${conf} (not overwritten)"
    fi

    # Step 6: next-step guidance
    pc_info "installation complete"
    printf '\nNext steps:\n' >&2
    if [ -n "${reload_hint}" ]; then
        printf '  1. %s\n' "${reload_hint}" >&2
        printf '  2. Then run:  padded-cell build\n' >&2
    else
        printf '  1. Run:  padded-cell build\n' >&2
    fi
}
