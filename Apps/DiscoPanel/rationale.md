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
bind-mounted from `/DATA/AppData/discopanel/data/servers/<id>` (see *Data protection*
for how that path reaches Docker). Starting, stopping, the live console, RCON and status all go
through the same API. Without the socket the panel cannot run a single server. Talking to the
socket needs root or the host's `docker` group, whose gid differs between hosts.

At start-up DiscoPanel creates a bridge network `discopanel-network` for its servers (if it is
not there yet) and attaches its own container to it, so it reaches them by container name.

## What the app does through the socket

- Creates, starts, stops and removes containers labelled `discopanel.managed=true`, one per
  Minecraft server, each with a memory limit and bounded json-file logs (10m × 3).
- Publishes each server's game port on the host (`0.0.0.0:<port>`, 25565 upward) and its RCON
  port on `127.0.0.1` only. These are Minecraft protocol ports, not HTTP. Any additional port an
  admin adds to a server is published on `0.0.0.0` too, whatever it serves.
- Creates a container for each add-on module an admin adds to a server (see *Add-on modules*).
- Pulls the server images it needs (`itzg/minecraft-server`, the tag matching the server's Java
  version). These are chosen by the app at run time, per server, not by this listing.
- Stops its servers and their modules when it stops itself (except those the user put in Detached
  Mode, and a server that is still starting up). It does so one container at a time, up to 5 s
  each, hence `stop_grace_period: 2m`. The stopped containers stay, so restoring DiscoPanel's
  archive finds them again; the tips tell the user to delete servers in the panel before removing
  the app for good.

## Mitigations

- **A login is on as shipped.** Local auth is enabled; the first visitor creates the admin
  account and registration then closes (`DISCOPANEL_AUTH_LOCAL_ALLOW_REGISTRATION: "false"`,
  `DISCOPANEL_AUTH_ANONYMOUS_ACCESS: "false"`, upstream's defaults stated explicitly). More users
  only by an admin's invite. The panel is reached only through the platform's router; nothing
  in the compose is published.
- **No add-on module runs as shipped**, and only an admin (or a role an admin gave that right)
  can add one. See the next section for what adding one exposes.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket.
- Memory limit 512M on the panel itself; each Minecraft server has the limit set in the panel.

## Add-on modules: available, and outside the login

DiscoPanel can attach modules to a server: extra containers such as a map viewer, a status page
or a web RCON console. This listing does not turn them off, because v2.0.15 has no setting that
does: `DISCOPANEL_MODULE_ENABLED: "false"` only skips the module manager's start, and modules can
still be created and started. It also skips the manager's stop, so running modules would outlive
the panel. The listing therefore leaves it at upstream's default.

- **As added**, a built-in module's ports are set to go through DiscoPanel's own proxy, which is off
  by default and whose ports this listing does not publish, so nothing opens on the host.
- **When the admin switches a port to direct TCP binding**, Docker publishes it on `0.0.0.0`
  (8100–8199 by default). It is then reachable from the internet over plain HTTP, past the
  platform's router and DiscoPanel's login. Most modules have no login; RCON Web Admin has one,
  preset to the password `admin`.

That takes a deliberate action by a signed-in admin, and the tips say what it exposes.

## Alternatives considered

- **A Docker socket proxy** (read-only or filtered API): DiscoPanel needs create/start/stop,
  network create/connect and image pull, i.e. the write half of the API; a filter that allows
  it gives the same control.
- **Host networking** (upstream's recommendation): not needed. In bridge mode each server
  publishes its own port, and the panel is reached through the router.
- **Running as `$PUID:$PGID`**: the image has no support for it, and the socket's group is not
  known in advance.

## Data protection

As shipped, all state is under `/DATA/AppData/discopanel/`: `data/` (SQLite database with users,
settings and the JWT signing key; every server's world and config), `backups/` and `tmp/`. The app
does not mount user folders.

The containers DiscoPanel creates are bind-mounted by host path, so it translates its own paths:
`DISCOPANEL_DATA_DIR` is replaced by `DISCOPANEL_HOST_DATA_PATH`, and a path outside the first is
passed on unchanged. Upstream's example translates `/app/data` only. The built-in MC Backup module
mounts the backup directory, `/app/backups`, which would then be a folder of that name at the root
of the host. This listing translates `/app` to `/DATA/AppData/discopanel` instead (v2.0.15 uses the
variable for nothing else), so every path DiscoPanel itself hands out stays in the app folder:

- a Minecraft server mounts its own directory under `data/servers/`;
- a built-in module mounts nothing, or directories under its server's, and MC Backup also `backups/`.

An admin can go beyond that: a server's Docker overrides and a module's volumes accept any host path
or named volume. What is stored there is outside the app folder and not in its archive.
