# QDirStat — Rationale

## What deviation is being requested

The backend (`lscr.io/linuxserver/qdirstat`) bind-mounts **the whole of `/DATA`, read-only**
(`${DATA_ROOT:-/DATA}:/data:ro`), and it has no `user:`: like every linuxserver.io image, its
s6 init starts as root.

## Why it is necessary

QDirStat is a disk usage analyzer: showing what fills the server's storage is the whole app,
and on a personal server most of that space is in the user folders *and* in apps' data
(`/DATA/AppData`: media libraries, databases, caches, backups). A folder of its own would leave
nothing to analyse.

It has to be **one** mount of `/DATA`, not one mount per user folder. QDirStat never reads into
a mount point whose device is already mounted elsewhere (its "duplicate mount" rule, which
catches every bind mount from the same disk as `/config`), and no setting overrides it: with
four separate mounts, `/data/Documents` and the others show up as empty mount points. The
mount that QDirStat is asked to read is always read, so a single mount at `/data` works.

It is **read-only**: QDirStat only needs to read, and its cleanup actions (trash, delete,
custom commands) cannot change or delete anything under `/data`.

The root start is the image's own design (permission rule D3): s6 runs as root only to create
the desktop user with `PUID`/`PGID` and to own `/config`, then runs the desktop and QDirStat
as that user, so it reads `/data` only as far as `PUID:PGID` may. Nothing is written outside
its own app folder. No `privileged`, `cap_add`, host network or host PID namespace is used.

## How the user is told

The store description and the Tips both say that all of `/DATA` (Documents, Downloads,
Gallery, Media and every app's data) is mounted read-only, and that anyone who can open the app
can see the names and sizes of all those files and open the ones readable by the user. Access
is behind the AppShield single sign-on gate.
