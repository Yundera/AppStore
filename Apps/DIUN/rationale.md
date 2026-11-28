# DIUN — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`, read-only bind) is mounted into
   `socket-proxy` (`diun-socket-proxy`): a bind source outside `/DATA/AppData/diun/`
   (`data-under-datadir`).
2. **Root container** (`permissions`, rule D3): `tecnativa/docker-socket-proxy` runs as root,
   which reading the socket needs. It touches nothing else: no `/DATA` mount, no state.

`diun` itself runs as `$PUID:$PGID` and mounts only `/DATA/AppData/diun/data`. No service is
`privileged`, adds a capability, or uses the host network or PID namespace. Nothing is
published.

## Why it is necessary

DIUN's job is to know which images the containers of this PCS run, so that it can compare
each one with its registry. It learns this from the Docker API (its `docker` provider): it
lists the containers and inspects their images. There is no other source for that list.

## Mitigations

- **DIUN never holds the socket.** It talks to `tcp://diun-socket-proxy:2375`, a filtering
  proxy (HAProxy) that allows only `GET` on `/containers` and `/images`, plus the `/_ping`
  and `/version` calls the Docker client makes first (`CONTAINERS=1`, `IMAGES=1`,
  `POST=0`, `EVENTS=0`; every other section stays at the image's default `0`). Creating,
  starting, stopping or exec'ing into a container, and every network, volume, secret or
  swarm call, is refused by the proxy.
- The socket is mounted `:ro` in the proxy.
- The proxy is on the app's own network `diun` only, not on the shared `pcs` network, and
  exposes its port to that network only, so no other app can reach it.
- DIUN only reads; it never updates or restarts anything. Updates stay the user's choice.
- The listing is `audience: technical`, and the description says before install that DIUN
  reads the container list through the Docker socket.

## Alternatives considered

- **Mounting the socket into DIUN directly** (upstream's compose): gives DIUN, and anything
  that compromised it, full control of the Docker daemon. The proxy limits it to reads.
- **DIUN's file provider** (a hand-written list of images): no socket at all, but the user
  would have to keep the list in step with every app installed, which defeats the purpose.

## Data protection

DIUN's only state is `/DATA/AppData/diun/data/diun.db` (bbolt): the manifest digests it
has already seen, so that it notifies once per update rather than at every check. The
proxy keeps no state. Notification settings are the app's inputs, kept in its `.env`.
