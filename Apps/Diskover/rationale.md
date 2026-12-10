# Diskover — Rationale

## What exception is requested

`permissions` (rule D3): `diskover-app` uses the LinuxServer.io image, whose init runs as
root and then drops to `PUID:PGID` (user `abc`) for nginx, PHP and every crawl. The service
bind-mounts the user folders `/DATA/Documents`, `/DATA/Downloads`, `/DATA/Gallery` and
`/DATA/Media` into `/data`, **read-only**.

No `privileged`, no `cap_add`, no host network or PID namespace.

## Why it is necessary

Diskover is a file indexer: the user folders are what it exists to index. The image has no
supported non-root mode (its nginx listens on port 80 and its cron daemon, which runs the
scheduled crawls, needs root to switch to `abc`).

## Mitigations

- Every user-folder mount is `:ro`: Diskover can read file metadata and never write, rename
  or delete anything there. The root init only chowns `/config` (the app folder).
- The crawler and the web app run as `PUID:PGID`, the owner of the user folders.
- The mounts are disclosed in the store description and the tips.
- The web UI is reachable only through the AppShield gate (SSO); `diskover-app` and
  Elasticsearch are on the app's own network with no route and no published port.
  Elasticsearch runs without its own security layer for that reason: nothing but
  `diskover-app` can reach it.

## Diskover's own default login

Behind the gate, diskover-web has its own login, created by the image with Diskover's
documented default (`diskover` / `darkdata`). It is not set by this listing and cannot be set
from outside the app (the image creates it in its SQLite database). On first sign-in Diskover
forces the user to replace it, and the gate means nobody but the box's users can reach it
before then. The tips document it.

## Alternatives considered

- Mounting `/DATA` whole: rejected; it would expose every app's data and secrets.
- `user: $PUID:$PGID` on the LinuxServer image: nginx cannot bind port 80 and cron cannot run.

## Data protection

All state is in the app folder: `config/` (users, settings, crontab), `elasticsearch/` (the
index) and `gate/` (sessions). The index can always be rebuilt from the user folders.