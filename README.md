# padded-cell

A single Bash CLI that manages a disposable Debian Linux dev container with a persistent bind-mounted home directory. The container holds the tools and is ephemeral. The home directory holds your data and config and survives every rebuild. Works on macOS and Linux with Docker or Podman.

## Install

```bash
git clone <this repo>
cd padded-cell
./padded-cell install
# then: source ~/.zshrc  (or restart your shell)
```

## Build

One-time after install, and again whenever you change `PACKAGES` or `DEBIAN_SUITE`:

```bash
padded-cell build
```

## Run

```bash
padded-cell run              # interactive shell
padded-cell run nvim         # run a command directly
padded-cell run -- ls -la    # pass flags to the command
```

## Config reference

The config file lives at `~/.config/padded-cell.conf`. On first install, padded-cell copies `padded-cell.conf.example` there. Every key is optional; defaults apply when unset. The file is plain Bash and is sourced directly.

| Key | Default | Description |
|-----|---------|-------------|
| `USERNAME` | `id -un` (host login) | Username inside the container. |
| `UID_OVERRIDE` | _(host UID)_ | Override the UID used inside the container. |
| `GID_OVERRIDE` | _(host GID)_ | Override the GID used inside the container. |
| `LOCALE` | `C.UTF-8` | Locale set inside the container. |
| `TZ` | `America/Denver` | Timezone set inside the container. |
| `DEBIAN_SUITE` | `testing` | Debian suite used when building the image. |
| `IMAGE` | `padded-cell` | Name (and optional tag) of the built image. |
| `CONTAINER_HOSTNAME` | `padded-cell` | Hostname inside the container. |
| `HOST_HOME` | `$HOME/padded-cell-home` | Host directory bind-mounted as the container user's `$HOME`. |
| `RUNTIME` | _(auto)_ | Runtime flavor. Values: `docker-desktop`, `colima`, `docker`, `podman`, `podman-machine`. Leave empty to auto-detect (precedence: docker > podman; on macOS the active Docker context is inspected to distinguish colima vs docker-desktop). |
| `COLIMA_PROFILE` | `default` | Colima profile name. Used only when `RUNTIME=colima`. |
| `PODMAN_MACHINE` | `podman-machine-default` | Podman machine name. Used only when `RUNTIME=podman-machine`. |
| `PACKAGES` | _(see example)_ | Bash array. The user toolchain installed on top of the base image. Base packages (`bash`, `ca-certificates`, `tzdata`, `ncurses-term`, `sudo`) are baked into the Dockerfile and not listed here. |
| `EXTRA_MOUNTS` | _(none)_ | Bash array of `host:container` path pairs for extra bind mounts at run time. |
| `EXTRA_BUILD_ARGS` | _(none)_ | Raw flags appended to `docker build` (or equivalent). |
| `EXTRA_RUN_ARGS` | _(none)_ | Raw flags appended to `docker run` (or equivalent). |

## Runtime / provider matrix

| Provider | macOS | Linux | Notes |
|----------|-------|-------|-------|
| `docker-desktop` | yes | yes | Auto-started if installed and stopped. |
| `colima` | yes | no | Auto-started if installed and stopped. One-time setup required. |
| `docker` (native) | no | yes | Must be running as a system service. |
| `podman` | no | yes | Rootless. Auto-detects whether `--userns=keep-id` is needed. |
| `podman-machine` | yes | no | Auto-started if installed and stopped. One-time setup required. |

Auto-detect precedence: docker > podman. Force a specific provider with `RUNTIME=<value>`.

## One-time provider setup

padded-cell only starts an existing VM. It never creates or configures one. Run these commands once yourself before using padded-cell with colima or podman-machine.

```bash
# colima (recommended for macOS):
colima start -p default --cpu 4 --memory 8 --vm-type=vz --mount-type=virtiofs

# podman machine:
podman machine init podman-machine-default
podman machine start podman-machine-default
```

## Guardrail

**padded-cell never installs or modifies host software.** If a required runtime or VM provider is not installed, padded-cell exits with guidance. Install the runtime yourself.

## Development

Run `shellcheck padded-cell lib/*.sh` before submitting.
