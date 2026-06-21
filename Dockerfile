ARG DEBIAN_SUITE=testing
FROM debian:${DEBIAN_SUITE}

ARG USERNAME=dev
ARG UID=501
ARG GID=20
ARG TZ=America/Denver
ARG LOCALE=C.UTF-8

ENV DEBIAN_FRONTEND=noninteractive \
    LANG=${LOCALE} \
    LC_ALL=${LOCALE} \
    TZ=${TZ}

# Always-needed base. ncurses-term carries the alacritty terminfo entry.
# sudo lets me trial packages by hand inside the container.
# man-db+less make `man` work; bash-completion enables subcommand completion.
RUN apt-get update && apt-get install -y --no-install-recommends \
        bash ca-certificates tzdata ncurses-term sudo \
        man-db less bash-completion \
    && ln -sf "/usr/share/zoneinfo/${TZ}" /etc/localtime \
    && rm -rf /var/lib/apt/lists/*

# User toolchain from PACKAGES build arg (empty = skip).
# fd-find ships the binary as `fdfind`; symlink to `fd` for compatibility.
ARG PACKAGES=""
RUN apt-get update \
    && if [ -n "${PACKAGES}" ]; then apt-get install -y --no-install-recommends ${PACKAGES}; fi \
    && if command -v fdfind >/dev/null 2>&1; then ln -sf "$(command -v fdfind)" /usr/local/bin/fd; fi \
    && rm -rf /var/lib/apt/lists/*

# Match the host user so bind-mounted files are owned by me.
# Passwordless sudo: safe in this sandbox.
RUN groupadd -g "${GID}" "${USERNAME}" 2>/dev/null || true \
    && useradd -m -u "${UID}" -g "${GID}" -s /bin/bash "${USERNAME}" 2>/dev/null || true \
    && if [ "$(getent passwd "${USERNAME}" | cut -d: -f3)" != "${UID}" ]; then \
         echo "padded-cell: user ${USERNAME} was not created with UID ${UID}" >&2; exit 1; \
       fi \
    && echo "${USERNAME} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${USERNAME}" \
    && chmod 0440 "/etc/sudoers.d/${USERNAME}"

COPY entrypoint.sh /usr/local/bin/padded-cell-init
RUN chmod 0755 /usr/local/bin/padded-cell-init

USER ${USERNAME}
WORKDIR /home/${USERNAME}
ENTRYPOINT ["/usr/local/bin/padded-cell-init"]
CMD ["bash", "-l"]
