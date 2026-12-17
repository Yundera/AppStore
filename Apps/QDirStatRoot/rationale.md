# QDirStat (root) — Rationale

## What deviation is being requested

Two, both in the same direction:

1. The backend mounts the **host's root filesystem** (`/`), read-only, at `/host`, through a
   local volume (`hostroot`: `type: none`, `device: /`, `o: bind,ro`). That is `/DATA` *and*
   `/var` (Docker's images, containers, volumes and logs; the journal), `/tmp`, `/home`,
   `/root`, `/etc`, `/usr`, `/opt`, `/boot`.
2. The desktop and QDirStat run as **root** (`PUID=0`, `PGID=0` in the linuxserver.io image),
   so file permissions hide nothing on that disk.

Everything else (the AppShield gate, the app-private network, the resources, the folders under
`/DATA/AppData/qdirstatroot/`) is the same as `Apps/QDirStat`.

## Why it is necessary

`Apps/QDirStat` already covers the user's data: it mounts `/DATA` read-only and runs as
`$PUID:$PGID`. This app is the other one, the administrator's disk analyzer, the way
`Apps/FileBrowserRoot` and `Apps/ClaudeCodeRoot` stand beside their standard apps. Without the
host mount or the root user it would do nothing `QDirStat` does not, so the deviation *is* the
app.

What it exists for lies outside `/DATA` or outside the server user's permissions: a disk filled
by Docker (`/var/lib/docker`: image layers, container logs, leftover volumes), by the journal or
logs, by `/tmp`, or by the app folders under `/DATA/AppData` that belong to another uid (databases,
`nobody`-owned gates) and that `QDirStat` shows as unreadable.

## Why it is shaped this way

**Read-only.** QDirStat only needs to read. Its cleanup actions (trash, delete, custom commands)
fail on the read-only mount, so nothing in the app can change a file on the host.

**Non-recursive.** The volume is a plain `bind`, not an `rbind`: only the root filesystem itself
is seen, not the filesystems mounted on it. This closes a hole a plain `- /:/host:ro` leaves
open: that recursive bind also carries `/run`, and a read-only mount does not stop a `connect()`
on a unix socket, so root in the container can talk to `/host/run/docker.sock` (tested on
holyhorse 2026-12-17: the Docker API answers) and so to the whole host. The same goes for systemd's
and D-Bus's sockets. With the non-recursive bind, `/host/run`, `/host/proc`, `/host/sys` and
`/host/dev` are the empty directories of the disk, and `/host/run/docker.sock` does not exist.
On a Yundera box `/DATA` is a folder on the root filesystem, so it is included.

**Private.** The bind is also `private`. `/` is a shared mount (systemd's default), and a bind
of it joins its peer group: every container the host starts afterwards mounts its root
filesystem, read-write, inside the bind as well (seen on holyhorse 2026-12-17 with a plain
`bind,ro`). The container gets a copy of the bind when it starts, so a container started in
that window (at boot, all of them start together) would sit writable under `/host`, `maison-app`
and its Docker socket included. A private bind receives no mount from the host.

Compose's own spelling of this, `bind: { recursive: disabled }`, is rejected by the Compose 2.27
that Maison runs, hence the local volume. A local volume with options holds no data: removing it
(Maison's storage cleanup, after an uninstall) only unmounts the bind, and the mount being
read-only makes that safe twice over.

**What remains reachable.** Unix sockets stored *on* the disk (some apps keep an IPC socket in
their own `/DATA/AppData` folder) can still be connected to, as root. Each reaches one app, not
the host, and none is Docker's, systemd's or D-Bus's.

**Root in a plain container.** No `privileged`, `cap_add`, host network or host PID namespace is
used; root here is the container's root, which can read the read-only mount and nothing more of
the host.

## How the user is told

- `audience: technical`: the store hides the app unless the owner turned on *Show technical
  apps*.
- The title says **(root)**, and the tagline says it is for administrators.
- The description and the Tips say, in bold, that the app reads every file on the server as
  root and that anyone who can open it can read all of it, secrets included; the Tips ask to
  keep it to administrators and to uninstall it when done, and the description points to
  `QDirStat` for the user's own folders.
- Access is behind the AppShield single sign-on gate.
