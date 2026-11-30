# Docker Cron Restart Notifier — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`, bound read-only) is mounted into
   `socket-proxy` (`dockercronrestartnotifier-socket-proxy`). That is a bind source outside
   `/DATA/AppData/dockercronrestartnotifier/` (`data-under-datadir`).
2. **Root containers** (`permissions`, rule D3):
   - `tecnativa/docker-socket-proxy` runs as root, because using the socket needs it. It
     touches nothing else: it has no `/DATA` mount and keeps no state.
   - `notifier` (`deduard/tools`) runs as root too, because the image's busybox `crond`
     installs its crontab under `/var/spool/cron` at start. It mounts nothing from the host:
     its only filesystem addition is a tmpfs, and it reaches Docker over TCP through the proxy.

No service is `privileged`, adds a capability, or uses the host network or PID namespace.
Nothing is published, and neither service is on the shared `pcs` network.

## Why it is necessary

The app's whole job is to stop and start other containers of this PCS on a schedule. The
Docker API is the only way to do that, and the API is reached through the socket.

## Mitigations

- **The notifier never holds the socket.** It talks to
  `tcp://dockercronrestartnotifier-socket-proxy:2375`, an HAProxy whose whole configuration
  ships inline in the compose (`configs:`). It replaces the image's template and allows only:
  - `GET /_ping` and `GET /version`, which a Docker client calls first;
  - `GET /containers/<name>/json`: inspect one container;
  - `POST /containers/<name>/stop` and `POST /containers/<name>/start`.

  Everything else is denied. That includes listing containers, create, remove, kill, exec,
  attach, logs, archive/copy, update, and every image, network, volume, system, secret and
  swarm call. The image's own environment switches are not used: its `CONTAINERS=1` +
  `POST=1`, which upstream documents for this app, would also allow creating containers and
  exec'ing into them, and that amounts to root on the host.
- The socket is mounted `:ro` in the proxy.
- The proxy is on the app's own network `dockercronrestartnotifier` only, and exposes its port
  to that network only, so no other app can reach it.
- Which containers are restarted is the user's own list (`RESTART_CONTAINERS`), and the store
  card says before install what the app is given. The listing is `audience: technical`.

## Alternatives considered

- **Mounting the socket into the notifier directly** (upstream's and the reference listing's
  compose): this gives the app, and anything that compromises it, full control of the Docker
  daemon.
- **Upstream's suggested proxy settings** (`CONTAINERS=1`, `POST=1`): these allow every
  `POST`/`DELETE` under `/containers`, including create and exec. The inline configuration
  narrows that to the three calls the app makes.

## Data protection

The app keeps no state. Its settings are the app's inputs, which Maison keeps in the app's
`.env` in the app folder. Each run's output goes to the container log, which is bounded by
`logging:`. The image's `/var/log/restart-notifier` volume is replaced by a tmpfs that holds
only a link to that log, so no anonymous volume is created. The proxy keeps no state.
