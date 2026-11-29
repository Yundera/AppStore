# Dockhand — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `dockhand-app`: a bind
   source outside `/DATA/AppData/dockhand/` (`data-under-datadir`, `permissions`), and in effect
   full control of the host's Docker daemon.
2. **The image's entrypoint starts as root** (`fnsys/dockhand` sets no `USER`) only to prepare
   its user: with `PUID`/`PGID` set, it creates a user with that uid/gid, adds it to the group
   that owns the Docker socket, chowns its own data subdirectories and then runs Dockhand as
   `$PUID:$PGID` (`su-exec`). Everything it writes is in its own app folder
   (`/DATA/AppData/dockhand/data`); the one thing it touches outside `/DATA` is the socket.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

Dockhand is a Docker management app: listing, starting, stopping, inspecting and removing
containers, images, volumes and networks, following logs, opening a terminal in a container
and deploying Compose stacks are all Docker API calls against the daemon. Without the socket it
can do nothing on this box. The socket's group differs between hosts, which is why the image's
entrypoint looks it up at start rather than the listing naming a gid.

Stacks are kept in `/app/data/stacks`. `HOST_DATA_DIR` gives Dockhand the host side of that
bind, so it rewrites a stack's relative bind mounts (`./data`) to host paths before handing the
stack to the host's daemon; with any other path they would point nowhere.

## What the app does through the socket

- Shows and controls every container on the box, the apps installed by this dashboard
  included, and runs the stacks the user writes or pulls from Git. The images those stacks use
  are chosen by the user, not by this listing. The tips tell the user to manage store apps from
  the dashboard.
- Opens a shell in containers the user picks (its terminal feature) and browses their files.

## Mitigations

- **A login is on as shipped**: the AppShield gate (`dockhand`) is the only routed service and
  signs the user in with the box's single sign-on (its generated password where there is none).
  Dockhand itself is on the app's own network only and publishes nothing, so it cannot be
  reached around the gate. Dockhand's own user accounts are optional and can be added on top.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket. The tips say that ports a stack publishes have no login in front of
  them, and that stacks keep running after Dockhand is uninstalled.
- Memory limit 512M on Dockhand, 128M on the gate.

## Alternatives considered

- **A Docker socket proxy** (read-only or filtered API): Dockhand needs to create, start, stop
  and remove containers, networks and volumes, exec into containers and pull images, i.e. the
  write half of the API; a filter that allows it gives the same control.

## Data protection

All of Dockhand's state is under `/DATA/AppData/dockhand/data/`: `db/` (SQLite database with
settings, environments and users), `.encryption_key` (encrypts the secrets stored in the
database), `stacks/` (one folder per stack with its compose file, `.env` and, through relative
bind mounts, its data), `git-repos/`, `icons/` and `snapshots/`. All of it is in the app's
archive on uninstall. The app does not mount user folders.
