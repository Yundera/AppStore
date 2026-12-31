# Arcane — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `arcane`: a bind
   source outside `/DATA/AppData/arcane/` (`data-under-datadir`, `permissions`), and in effect
   full control of the host's Docker daemon.
2. **The image starts as root** (its Dockerfile sets `USER 0:0`) only to prepare its runtime:
   with `PUID`/`PGID` set, Arcane maps the Docker socket's group for that user and then runs as
   `$PUID:$PGID`. Everything it writes is in its own app folder (`/DATA/AppData/arcane/data`,
   `/DATA/AppData/arcane/projects` and `/DATA/AppData/arcane/builds`); the one thing it
   touches outside `/DATA` is the socket.

No `privileged`, no `cap_add`, no host network or PID namespace, and no published port. The
reference (Umbrel) deployment runs a privileged Docker-in-Docker daemon on the host network;
this listing does not: it uses the box's own daemon through the socket instead, as
`Apps/Dockge` and `Apps/Dockhand` do.

## Why it is necessary

Arcane is a Docker management app: listing, starting, stopping, inspecting and removing
containers, images, volumes and networks, following logs, opening a terminal in a container
and deploying Compose projects are all Docker API calls against the daemon. Without the socket
it can do nothing on this box.

Projects are kept in `/DATA/AppData/arcane/projects`, mounted at the same path inside the
container (`ARCANE_PROJECTS_DIRECTORY`), so a project's relative bind mounts (`./data`) resolve
to the same folder when the host's daemon reads them.

## What the app does through the socket

- Shows and controls every container on the box, the apps installed by this dashboard
  included, and runs the projects the user writes, picks from templates or syncs from Git. The
  images those projects use are chosen by the user, not by this listing. The tips tell the user
  to manage store apps from the dashboard.
- Opens a shell in containers the user picks (its terminal feature), browses volumes, and can
  start short-lived helper containers for features the user invokes (image vulnerability
  scans, volume backups).

## Mitigations

- **A login is on as shipped**: Arcane's own login, with the first administrator (`arcane`)
  created from a password generated per install (`ARCANE_DEFAULT_ADMIN_PASSWORD`, Arcane's
  documented variable) and shown in the Credentials dialog. Arcane has no public sign-up: further
  users are created by an administrator.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket. The tips say that ports a project publishes have no login in front
  of them, and that projects keep running after Arcane is uninstalled.
- Memory limit 512M.

## Alternatives considered

- **A Docker socket proxy** (upstream documents one): Arcane needs to create, start, stop and
  remove containers, networks and volumes, exec into containers and pull images, i.e. the write
  half of the API; a filter that allows it gives the same control.

## Data protection

All of Arcane's state is under `/DATA/AppData/arcane/`: `data/` (SQLite database with users,
settings, environments and encrypted credentials, templates, Git working copies),
`projects/` (one folder per project with its compose file, `.env` and, through relative bind
mounts, its data) and `builds/` (the image build workspace, `/builds` in the container).
All of it is in the app's archive on uninstall. Named volumes that a
project or Arcane's volume-backup feature creates are Docker's, as for any container on the
box. The app does not mount user folders.
