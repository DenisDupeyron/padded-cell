#!/usr/bin/env bash
set -e

# The bind-mounted home starts empty and hides the image's /etc/skel copy,
# so seed skeleton dotfiles once per home (the sentinel prevents re-seeding,
# preserving any the user later removes on purpose).
if [ ! -e "${HOME}/.padded-cell-seeded" ]; then
    cp -rn /etc/skel/. "${HOME}/" 2>/dev/null || true
    touch "${HOME}/.padded-cell-seeded" 2>/dev/null || true
fi

exec "$@"
