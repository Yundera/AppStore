# Dockge — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `dockge`: a bind source
   outside `/DATA/AppData/dockge/` (`data-under-datadir`), and in effect full control of the
   host's Docker daemon.
2. **Root container** (`permissions`, rule D3): `louislam/dockge` sets no `USER`, and the
   service runs as root. Everything it writes is in its own app folder
   (`/DATA/AppData/dockge/data` and `/DATA/AppData/dockge/stacks`); the one thing it touches
   outside `/DATA` is the socket above.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

Dockge is a manager for Docker Compose stacks: every action in its UI (deploy, start, stop,
restart, update, delete, logs, status) is a `docker compose` command it runs against the
Docker daemon, for the `compose.yaml` of a stack kept in its stacks folder. Without the socket
it cannot do anything at all. Talking to the socket needs root or the host's `docker` group,
whose gid differs between hosts.

The stacks folder is mounted at the **same path inside the container as on the host**
(`${DATA_ROOT:-/DATA}/AppData/dockge/stacks`, also given as `DOCKGE_STACKS_DIR`), as upstream
requires: Dockge passes each stack's compose file to the host's daemon, and the daemon resolves
the stack's relative bind mounts (`./data`) on the host. With any other path they would point
nowhere.

## What the app does through the socket

- Runs `docker compose` (up, down, stop, restart, pull) for the stacks in its stacks folder,
  which the user writes in the UI. The images those stacks use are chosen by the user, not by
  this listing.
- Lists the box's compose projects and containers to show their status. Projects that are not
  in its stacks folder (the apps installed by this dashboard among them) are listed too, and
  the socket would let Dockge act on them; their compose files are not in its stacks folder,
  so it does not edit them. The tips tell the user to manage store apps from the dashboard.
- The interactive shell on the Dockge container itself is off (`DOCKGE_ENABLE_CONSOLE: "false"`,
  upstream's default).

## Mitigations

- **A login is on as shipped.** The first visitor creates the one admin account; Dockge then
  refuses setup for good ("Dockge has been initialized") and has no sign-up. The UI is reached
  only through the platform's router; nothing in the compose is published.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket. The tips say that ports a stack publishes have no login in front of
  them, and that stacks keep running after Dockge is uninstalled.
- Memory limit 512M on Dockge itself.

## Alternatives considered

- **A Docker socket proxy** (read-only or filtered API): Dockge needs to create, start, stop and
  remove containers, networks and volumes and to pull images, i.e. the write half of the API; a
  filter that allows it gives the same control.
- **Running as `$PUID:$PGID`**: the socket's group is not known in advance, and the image does
  not support it.

## Data protection

All of Dockge's state is under `/DATA/AppData/dockge/`: `data/` (SQLite database with the
admin account, settings and the session secret) and `stacks/` (one folder per stack, with its
`compose.yaml`, `.env` and, through relative bind mounts, its data). Both are in the app's
archive on uninstall. The app does not mount user folders.
