# DiscoPanel — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `discopanel`: a bind
   source outside `/DATA/AppData/discopanel/` (`data-under-datadir`), and in effect full control
   of the host's Docker daemon.
2. **Root container** (`permissions`, rule D3): `nickheyer/discopanel` sets no `USER`, and the
   service runs as root. Everything it writes is in its own app folder; the one thing it touches
   outside `/DATA` is the socket above.

No `privileged`, no `cap_add`, no host network or PID namespace. Upstream's compose recommends
`network_mode: host`; this listing uses upstream's documented bridge mode instead.

## Why it is necessary

DiscoPanel is a Minecraft server manager whose design is "one server, one container": creating
a server in the panel pulls the `itzg/minecraft-server` image (or an image for the chosen Java
version) and creates a container for it through the Docker API, with the server's world
bind-mounted from `/DATA/AppData/discopanel/data/servers/<id>` (passed to Docker through
`DISCOPANEL_HOST_DATA_PATH`). Starting, stopping, the live console, RCON and status all go
through the same API. Without the socket the panel cannot run a single server. Talking to the
socket needs root or the host's `docker` group, whose gid differs between hosts.

At start-up DiscoPanel creates a bridge network `discopanel-network` for its servers (if it is
not there yet) and attaches its own container to it, so it reaches them by container name.

## What the app does through the socket

- Creates, starts, stops and removes containers labelled `discopanel.managed=true`, one per
  Minecraft server, each with a memory limit and bounded json-file logs (10m × 3).
- Publishes each server's game port on the host (`0.0.0.0:<port>`, 25565 upward) and its RCON
  port on `127.0.0.1` only. These are Minecraft protocol ports, not HTTP.
- Pulls the server images it needs (`itzg/minecraft-server`, the tag matching the server's Java
  version). These are chosen by the app at run time, per server, not by this listing.
- Stops its servers when it stops itself (except a server the user put in Detached Mode). The
  stopped containers stay, so restoring DiscoPanel's archive finds them again; the tips tell the
  user to delete servers in the panel before removing the app for good.

## Mitigations

- **A login is on as shipped.** Local auth is enabled; the first visitor creates the admin
  account and registration then closes (`DISCOPANEL_AUTH_LOCAL_ALLOW_REGISTRATION: "false"`,
  `DISCOPANEL_AUTH_ANONYMOUS_ACCESS: "false"`, upstream's defaults stated explicitly). More users
  only by an admin's invite. The panel is reached only through the platform's router; nothing
  in the compose is published.
- **Modules are off** (`DISCOPANEL_MODULE_ENABLED: "false"`). DiscoPanel's modules are extra
  containers that publish their own web ports (8100–8199) on the host, which would bypass the
  platform's router and the login.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket.
- Memory limit 512M on the panel itself; each Minecraft server has the limit set in the panel.

## Alternatives considered

- **A Docker socket proxy** (read-only or filtered API): DiscoPanel needs create/start/stop,
  network create/connect and image pull, i.e. the write half of the API; a filter that allows
  it gives the same control.
- **Host networking** (upstream's recommendation): not needed. In bridge mode each server
  publishes its own port, and the panel is reached through the router.
- **Running as `$PUID:$PGID`**: the image has no support for it, and the socket's group is not
  known in advance.

## Data protection

All state is under `/DATA/AppData/discopanel/`: `data/` (SQLite database with users, settings
and the JWT signing key; every server's world and config), `backups/` and `tmp/`. The app does
not mount user folders. The Minecraft containers it creates mount only their own directory
under `data/servers/`.
