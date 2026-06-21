#!/usr/bin/env bash
# lib/home.sh — per-start-directory home resolution for padded-cell.
# Source this file; do not execute directly.
#
# Each starting directory gets its own private home directory under the state
# dir, named "<sanitized-basename>-YYYYMMDDHHMMSS". The mapping from absolute
# start path to home name is recorded in an index file so the SAME start path
# always resolves to the SAME home (stable identity), immune to basename
# collisions between different paths.

[ -n "${_PC_HOME_SH:-}" ] && return 0
_PC_HOME_SH=1

# shellcheck source=lib/common.sh
. "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/common.sh"

# pc_state_dir
# Echoes the padded-cell state directory (honors XDG_STATE_HOME).
pc_state_dir() {
    echo "${XDG_STATE_HOME:-${HOME}/.local/state}/padded-cell"
}

# pc_index_file
# Echoes the path->home index file inside the state dir.
pc_index_file() {
    echo "$(pc_state_dir)/index.tsv"
}

# pc_sanitize_token <string>
# Reduces an arbitrary string to a token safe for both a container --name and a
# --hostname: non-alphanumerics become hyphens, runs collapse, leading/trailing
# hyphens are stripped, and the result is truncated to 40 characters. Falls back
# to "dir" if nothing usable remains.
pc_sanitize_token() {
    local s
    s="$(printf '%s' "${1}" | tr -c 'a-zA-Z0-9' '-')"
    while [ "${s}" != "${s//--/-}" ]; do
        s="${s//--/-}"
    done
    s="${s#-}"
    s="${s%-}"
    [ -z "${s}" ] && s="dir"
    s="${s:0:40}"
    s="${s%-}"
    printf '%s' "${s}"
}

# pc_home_name_taken <name> <index_file>
# True if a home of this name already exists or the name is already recorded.
pc_home_name_taken() {
    local name="${1}" index="${2}"
    [ -e "$(pc_state_dir)/${name}" ] && return 0
    [ -f "${index}" ] || return 1
    awk -F'\t' -v n="${name}" '$2==n{found=1} END{exit !found}' "${index}"
}

# pc_resolve_home <start_dir>
# Resolves (and creates if needed) the private home directory for start_dir.
# Echoes the home directory NAME (not the full path). The full path is always
# "$(pc_state_dir)/<name>". Reuses the recorded name for a known start path;
# otherwise mints a new timestamped name and records it in the index.
pc_resolve_home() {
    local start_dir="${1:?pc_resolve_home requires start_dir}"
    local state index name base ts candidate suffix home_dir lock _tries

    if [ "${start_dir}" = "/" ]; then
        pc_die "refusing to use / as a working directory"
    fi
    if [ -n "${HOME:-}" ] && [ "${start_dir}" = "${HOME}" ]; then
        pc_die "refusing to use your home directory (${HOME}) as a working directory; run padded-cell from a project subdirectory"
    fi
    case "${start_dir}" in
        *$'\t'*|*$'\n'*)
            pc_die "working directory path contains a tab or newline, which is unsupported" ;;
    esac

    state="$(pc_state_dir)"
    index="$(pc_index_file)"
    mkdir -p "${state}" || pc_die "could not create state dir: ${state}"

    # Serialize the index read-mint-write so concurrent first runs from the same
    # directory agree on one home. Best-effort: if the lock cannot be taken
    # (e.g. a stale lock from a killed process), proceed after a short wait since
    # a duplicate row is harmless (first match wins). The EXIT trap releases the
    # lock on every path, including pc_die, because this runs in a $() subshell.
    lock="${state}/.index.lock"
    _tries=0
    while ! mkdir "${lock}" 2>/dev/null; do
        _tries=$((_tries + 1))
        [ "${_tries}" -ge 50 ] && break
        sleep 0.1
    done
    # shellcheck disable=SC2064
    trap "rmdir '${lock}' 2>/dev/null || true" EXIT

    if [ -f "${index}" ]; then
        name="$(awk -F'\t' -v p="${start_dir}" '$1==p{print $2; exit}' "${index}")"
    fi

    if [ -n "${name:-}" ]; then
        case "${name}" in
            -*|*[!A-Za-z0-9-]*)
                pc_die "corrupt index entry for ${start_dir}: unsafe home name '${name}'" ;;
        esac
    fi

    if [ -z "${name:-}" ]; then
        base="$(pc_sanitize_token "$(basename "${start_dir}")")"
        ts="$(date +%Y%m%d%H%M%S)"
        candidate="${base}-${ts}"
        suffix=2
        while pc_home_name_taken "${candidate}" "${index}"; do
            candidate="${base}-${ts}-${suffix}"
            suffix=$((suffix + 1))
        done
        name="${candidate}"
        printf '%s\t%s\n' "${start_dir}" "${name}" >> "${index}" \
            || pc_die "could not write index: ${index}"
    fi

    home_dir="${state}/${name}"
    mkdir -p "${home_dir}" || pc_die "could not create home dir: ${home_dir}"
    printf '%s' "${name}"
}
