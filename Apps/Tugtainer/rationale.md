# Tugtainer — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `tugtainer-app`: a bind
   source outside `/DATA/AppData/tugtainer/` (`data-under-datadir`, `permissions`), and full
   control of the host's Docker daemon.
2. **Tugtainer runs as root.** `quenary/tugtainer` has no `USER`; nginx, supervisord and the
   Python backend run as root. It writes only its own app folder
   (`/DATA/AppData/tugtainer/data`), and outside `/DATA` it touches only the socket.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

Tugtainer is a container updater. Listing containers, pulling newer images, and stopping and
recreating a container on the new image are all Docker API calls, write calls included. Without
the socket it can do nothing. The image's documented deployment mounts the socket (or a socket
proxy with `POST`, `CONTAINERS`, `IMAGES` and `NETWORKS` allowed, which is the same power over
containers). It has no option to drop to `$PUID`.

## What the app does through the socket

- It lists every container on the box, the apps installed by this dashboard included, compares
  their images with the registries, and — when the user asks or schedules it — pulls the new
  image and recreates the container. It can also start, stop, restart and prune images.
- **Automatic updates are off by default** (upstream default; nothing in this listing turns
  them on). Self-update (`ALLOW_SELF_UPDATE`), update hooks that exec into containers
  (`ALLOW_HOOKS`) and the unauthenticated public API (`ENABLE_PUBLIC_API`) stay at their
  default, off.
- Both of the app's own containers carry `dev.quenary.tugtainer.protected=true`, so Tugtainer
  refuses to stop, restart or update itself or its gate.

## Mitigations

- **A login is on as shipped**: the AppShield gate (`tugtainer`) is the only routed service and
  signs the user in with the box's single sign-on (its generated password where there is none).
  `tugtainer-app` is on the app's own network only and publishes nothing, so it cannot be
  reached around the gate. `DISABLE_AUTH=true` (and `DISABLE_PASSWORD=true`) are set because the
  gate is the login; otherwise Tugtainer's first-run setup code would only be readable from the
  container log.
- The listing is `audience: technical`. The description says before install that the app holds
  the Docker socket, and the tips warn against auto-updating store apps and system containers.
- Memory limit 512M on Tugtainer, 128M on the gate.

## Data protection

Tugtainer's state is the SQLite database `tugtainer.db` under `/DATA/AppData/tugtainer/data/`
(`/tugtainer` in the container): settings, hosts, per-container switches, schedules, notification
URLs and update history. The gate's sessions are in `/DATA/AppData/tugtainer/gate/`. All of it is
in the app's archive on uninstall. The app does not mount user folders.
