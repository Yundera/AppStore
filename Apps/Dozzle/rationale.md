# Dozzle — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `dozzle-app`: a bind
   source outside `/DATA/AppData/dozzle/` (`data-under-datadir`, `permissions`), and in principle
   full control of the host's Docker daemon.
2. **Dozzle runs as root.** `amir20/dozzle` is a `scratch` image with no `USER`. It writes only
   its own app folder (`/DATA/AppData/dozzle/data`), and outside `/DATA` it touches only the
   socket.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

Dozzle is a Docker log viewer. The container list, the log streams and the CPU/memory graphs
are all Docker API calls against the daemon. Without the socket it can show nothing. Reading the
socket needs the socket's group, which differs between hosts, and the image has no shell or
entrypoint that could look the group up and drop to `$PUID` the way some images do. Running it
as root is the image's documented way to use it.

## What the app does through the socket

- It lists every container on the box, the apps installed by this dashboard included, and
  streams their logs and stats.
- The write features are **switched off and locked** by environment variables:
  `DOZZLE_ENABLE_ACTIONS=false` (no start/stop/restart/update), `DOZZLE_ENABLE_SHELL=false` (no
  shell into containers), `DOZZLE_AUTO_UPDATE=off` (no scheduled self-update or update of other
  containers) and `DOZZLE_AUTO_CLEANUP=off` (no scheduled prune of stopped containers and
  images). A setting given by an environment variable wins over Dozzle's settings file, and its
  setup wizard shows it read-only, so these cannot be turned on from the UI.

## Mitigations

- **A login is on as shipped**: the AppShield gate (`dozzle`) is the only routed service and
  signs the user in with the box's single sign-on (its generated password where there is none).
  Dozzle itself, and the small nginx router (`dozzle-router`) the gate passes requests through,
  are on the app's own network only and publish nothing, so neither can be reached around the gate. `DOZZLE_AUTH_PROVIDER=none` is set, and locked, because the gate is the login.
- The listing is `audience: technical`. The description says before install that the app holds
  the Docker socket, and the tips warn that logs can contain secrets.
- Memory limit 256M on Dozzle, 128M on the gate, 64M on the router.

## Alternatives considered

- **A read-only Docker socket proxy**: it would add a third service for an API that Dozzle, with
  its write features locked off, only reads anyway. The image cannot be made to drop root
  without a code change.

## Data protection

Dozzle keeps no logs. Its state is under `/DATA/AppData/dozzle/data/` (`/data` in the
container): `dozzle.yml` (settings), `notifications.yml` (alerts and their destinations),
`cloud.yml`, the install id and the keys it generates. The gate's sessions are in
`/DATA/AppData/dozzle/gate/`. All of it is in the app's archive on uninstall. The app does not
mount user folders.

