# Portainer — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `portainer`: a bind
   source outside `/DATA/AppData/portainer/` (`data-under-datadir`), and in effect full control
   of the host's Docker daemon.
2. **Root container** (`permissions`, rule D3): `portainer/portainer-ce` is built `FROM scratch`
   and sets no `USER`, so the service runs as root. Everything it writes is in its own app
   folder (`/DATA/AppData/portainer/data`); the one thing it touches outside `/DATA` is the
   socket above.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

Portainer is a management UI for Docker: every view (containers, images, volumes, networks,
stacks) and every action (start, stop, deploy, remove, logs, console) is a call to the Docker
Engine API. Without the socket the `local` environment has nothing to manage. Talking to the
socket needs root or the host's `docker` group, whose gid differs between hosts.

## What the app does through the socket

- Lists and manages the box's containers, images, volumes and networks, and deploys the
  containers and Compose stacks the user creates in its UI. The images they use are chosen by
  the user, not by this listing.
- It sees the apps installed by this dashboard too, and the socket would let it act on them.
  The tips tell the user to manage store apps from the dashboard.

## Mitigations

- **A login is on as shipped.** The `admin` account is created at first start with a password
  generated per install (`PORTAINER_ADMIN_PASSWORD`, `x-compose-app.secrets`), passed with
  Portainer's documented `--admin-password-file` flag and shown in the tile's Credentials
  dialog. Portainer CE has no self sign-up: further users are created by the admin. Because the
  admin exists from the start, Portainer's unauthenticated first-run "create the admin user"
  page never appears.
- The UI is reached only through the platform's router on the plain-HTTP port 9000; nothing is
  published (not 9443, not the Edge tunnel port 8000).
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket.
- Memory limit 512M.

## Alternatives considered

- **A Docker socket proxy** (filtered API): Portainer needs the write half of the API (create,
  start, stop and remove containers, pull images, manage volumes and networks); a filter that
  allows it gives the same control.
- **Running as `$PUID:$PGID`**: the socket's group is not known in advance, and the image has
  no user-switching entrypoint.

## Data protection

All of Portainer's state is in `/DATA/AppData/portainer/data` (`portainer.db` with users,
settings and environments, the Compose files of stacks deployed from the UI under `compose/`,
and its TLS keys). `secrets/admin-password` holds the initial password, re-rendered by Maison
from the app's `.env`. Both are in the app's archive on uninstall. The app does not mount user
folders.
