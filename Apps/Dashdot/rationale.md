# Dashdot — rationale

## Read-only mount of the host's root filesystem (`/:/mnt/host:ro`)

`dashdot-backend` bind-mounts the host's `/` at `/mnt/host`, **read-only**. This is the mount
dash. documents for every Docker install (`-v /:/mnt/host:ro`), and the app depends on it:

- the **storage** widget lists the host's mounts under `/mnt/host` and sums their size and use.
  Without the mount it can only see the container's overlay filesystem;
- the **server** widget reads the host's OS from `/mnt/host/etc/os-release` (or
  `/mnt/host/usr/lib/os-release`).

The bind source is outside `/DATA` (`data-under-datadir`), and it includes `/DATA` whole, the
personal folders too (`broad-mount-disclosure`). The `description` and `tips` say so before
install. The mount is `:ro`, so nothing on the host can be changed through it. dash. reads only
mount and size information and the os-release file, and it serves nothing from the filesystem.

## Root container (permissions, rule D3)

`mauricenino/dashdot` runs as the image's default user (root; the Dockerfile sets no `USER`).
It touches a path outside `/DATA` read-only, through the mount above. The image has no
`PUID`/`PGID` support, and a non-root user could not stat every host mount point.

## No privileged mode, no added capability

Upstream's example also sets `privileged: true`. This listing deliberately does **not**: no
`privileged`, no `cap_add`, no host network or PID namespace. That privilege is used for one
thing only: `nsenter` into the host's network namespace, to find the host's default interface
and read its traffic counters. Without it, dash.'s network widget can see only its own
container's virtual interface: a 10 Gb/s veth and the dashboard's own traffic. That would be
misleading, so the listing turns the widget off with
`DASHDOT_WIDGET_LIST: "os,cpu,storage,ram"`, upstream's default list minus `network`. That also
stops the background internet speed test, which runs only with the network widget. CPU, RAM,
storage and OS are read from `/proc`, `/sys` and the read-only mount, and are the host's real
figures without any privilege (verified on a demo box).

## No data volume (state-persistence)

dash. keeps no state: its configuration is the environment above, and its metrics are live
and kept in memory only. The brief's "state in /mnt/host" is the read-only host view described
above, not data the app writes. There is nothing to map under `/DATA/AppData/dashdot/`.

## `/manifest.json` is served outside the gate, by the app's own router

Browsers fetch a page's `<link rel=manifest>` without credentials. The SSO cookie never reaches
the gate, so it answers with a 302 to the login host, and the browser blocks that as a
cross-origin redirect and logs a console error on every load. `/manifest.json` is static PWA
metadata (name, colours, icon paths).

As in `Apps/ITTools`, the gate carries no `ALLOWED_PATHS`. `dashdot-router` (nginx, in front of
the gate) has one exact-match `location = /manifest.json`, proxied to the backend with that
fixed URI. Every other path goes through the gate: `/`, the live-metrics websocket
(`/socket/`), the `/load/*` and `/info` endpoints, and the gate's own `/AppShield/` endpoints.
`DASHDOT_DISABLE_INTEGRATIONS: "true"` also turns off dash.'s CORS and open integration API.
