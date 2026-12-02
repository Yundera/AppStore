# Dockpeek — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `dockpeek`: a bind
   source outside `/DATA/AppData/dockpeek/` (`data-under-datadir`), and in effect full control
   of the host's Docker daemon.
2. **Root container** (`permissions`, rule D3): `ghcr.io/dockpeek/dockpeek` sets no `USER`, and
   the service runs as root. It writes nothing to `/DATA`; the one thing it touches outside its
   container is the socket above.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

Dockpeek is a Docker dashboard: the container list, ports, status, logs and the update check
are all read from the Docker API, and its "update" action pulls an image and recreates a
container through the same API. Without the socket it shows nothing. Talking to the socket
needs root or the host's `docker` group, whose gid differs between hosts.

## What the app does through the socket

- Lists containers, their published ports, labels, status, health and stats, and streams logs.
- Checks registries for a newer image of a container's tag, and, when the user clicks
  **Update** on a container, pulls it and recreates that container. The tips tell the user not
  to do that to store apps or the dashboard's services, which are updated from the dashboard.
- Optionally prunes unused images when the user asks for it.

## Mitigations

- **A login is on as shipped.** Dockpeek's own login (`USERNAME` / `PASSWORD`, documented
  upstream), with a password generated per install under `x-compose-app.secrets` and shown in
  the Credentials dialog; `DISABLE_AUTH` is not set. The session-signing `SECRET_KEY` is a
  separate generated secret. The UI is reached only through the platform's router; nothing in
  the compose is published.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket.
- Memory limit 256M.

## Alternatives considered

- **A Docker socket proxy** (read-only API): it would remove the update and prune actions,
  which are half of what the app is for, and a filter that allows them gives the same control.
- **Running as `$PUID:$PGID`**: the socket's group is not known in advance, and the image does
  not support switching user.

## Data protection

Dockpeek keeps no state on disk: its account and settings come from the environment (the
app's `.env`, archived with the app folder on uninstall), and UI preferences live in the
browser. There is nothing to map, and it mounts no user folder.
