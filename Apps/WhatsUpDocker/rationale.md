# What's Up Docker — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`, read-only bind) is mounted into
   `socket-proxy` (`whatsupdocker-socket-proxy`): a bind source outside
   `/DATA/AppData/whatsupdocker/` (`data-under-datadir`).
2. **Root container** (`permissions`, rule D3): `tecnativa/docker-socket-proxy` runs as root,
   which reading the socket needs. It touches nothing else: no `/DATA` mount, no state.

`whatsupdocker` (WUD) itself runs as `$PUID:$PGID` and mounts only
`/DATA/AppData/whatsupdocker/store`. No service is `privileged`, adds a capability, or uses the
host network or PID namespace. Nothing is published.

## Why it is necessary

WUD's job is to know which images the containers of this PCS run, so that it can compare each
one with its registry. It learns this from the Docker API (its Docker watcher): it lists the
containers, inspects their images and follows container events. There is no other source for
that list.

## Mitigations

- **WUD never holds the socket.** Its default `local` watcher is pointed at
  `whatsupdocker-socket-proxy:2375` (`WUD_WATCHER_LOCAL_HOST` / `_PORT`), a filtering proxy
  (HAProxy) that allows only `GET` on `/containers`, `/images` and `/events`, plus the `/_ping`
  and `/version` calls the Docker client makes first (`CONTAINERS=1`, `IMAGES=1`, `EVENTS=1`,
  `POST=0`; every other section stays at the image's default `0`). Creating, starting, stopping
  or exec'ing into a container, and every network, volume, secret or swarm call, is refused.
- The socket is mounted `:ro` in the proxy.
- The proxy is on the app's own network `whatsupdocker` only, not on the shared `pcs` network,
  and exposes its port to that network only, so no other app can reach it.
- WUD's Docker and Docker Compose triggers (automatic updates) cannot work through this proxy,
  and none is configured. WUD reports; updating stays with the store and the user.
- WUD's own login is mandatory: the `admin` account is bootstrapped from
  `WUD_AUTH_ADMIN_PASSWORD`, a generated per-app secret shown under Credentials.
- The listing is `audience: technical`, and the description says before install that WUD reads
  the container list of the whole PCS through a read-only Docker proxy.

## Alternatives considered

- **Mounting the socket into WUD directly** (upstream's compose): gives WUD, and anything that
  compromised it, full control of the Docker daemon. The proxy limits it to reads, at the cost
  of WUD's auto-update triggers.

## Data protection

WUD's state is the SQLite database `/DATA/AppData/whatsupdocker/store/wud.sqlite` (`/store` in
the container): users, API tokens, watched containers and update history. The proxy keeps no
state. Notification and registry settings are environment variables, kept in the app's `.env`.
