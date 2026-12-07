# Portracker — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`, read-only bind) is mounted into
   `portracker-docker-proxy`. That bind source is outside `/DATA/AppData/portracker/`
   (`data-under-datadir`).
2. **Root containers** (`permissions`, rule D3):
   - `mostafawahied/portracker` sets no `USER` and runs as root. It writes only its own app
     folder (`/DATA/AppData/portracker/data`).
   - `tecnativa/docker-socket-proxy` runs as root so it can open the socket above.

The compose has no `privileged`, no `cap_add`, no host network or PID namespace, and no
published port.

## Why it is necessary

Portracker maps the ports that services use. On a PCS those services are Docker containers.
Their published and internal ports, compose projects and health are read from the Docker API.
Without access to that API the app shows only its own container.

## How the access is narrowed

- **Portracker does not get the socket.** It talks to Docker through
  `tecnativa/docker-socket-proxy` (`DOCKER_HOST=tcp://portracker-docker-proxy:2375`). The proxy
  allows only `GET`/`HEAD` (`POST=0`), and only on the containers, images, networks and info
  sections of the API. Portracker uses Docker only to read it, so it loses no feature, and a
  compromise of its web app cannot create, start, stop or exec into containers.
- The proxy sits only on the app's own `internal: true` network. No other app can reach it,
  and it cannot reach the internet.
- **The host-level privileges upstream suggests are deliberately left out.** These are
  `pid: host`, `cap_add: [SYS_PTRACE, SYS_ADMIN]` and `security_opt: apparmor:unconfined`.
  Upstream uses them only to list processes listening directly on the host, outside Docker.
  The description says those are not shown.
- **A login is on as shipped.** `ENABLE_AUTH=true` turns on Portracker's documented login. On
  the first visit its setup wizard creates the single admin account. After that, `POST
  /api/auth/setup` answers `400 Setup already completed`, and every UI and API path needs a
  session (anonymous `/api/servers` → 401). Peers use per-instance API keys.
  `SESSION_SECRET` is a generated per-app secret.
- The listing is `audience: technical`.

## Data protection

All state lives in `/data`, mapped to `/DATA/AppData/portracker/data`: the SQLite database
(admin account, peers, settings, API key hashes) and `peer-keys.key`, which encrypts stored
peer keys and is created beside the database. Sessions are held in memory by design, so a
restart signs users out. No user folder is mounted.
