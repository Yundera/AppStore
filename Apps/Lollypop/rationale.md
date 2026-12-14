# Lollypop — Rationale

## What deviation is being requested

The backend (`lscr.io/linuxserver/lollypop`) bind-mounts the box's shared Music folder,
`/DATA/Media/Music`, **read-only** at the desktop user's `~/Music` (`/config/Music`), and it has
no `user:`: like every linuxserver.io image, its s6 init starts as root.

## Why it is necessary

Lollypop is a music player; the user's music collection is what it plays. Mounting only an
empty folder of its own would leave nothing to play. `~/Music` is the folder Lollypop scans by
default, so the collection appears without any setup. The mount is read-only: Lollypop can list
and play the files but cannot change, tag or delete them. The rest of `/DATA/Media`, the other
user folders, other apps' data (`/DATA/AppData`) and `/DATA` as a whole are **not** mounted.

The root start is the image's own design (permission rule D3): s6 runs as root only to create
the desktop user with `PUID`/`PGID` and to own `/config`, then runs the desktop and Lollypop as
that user. No `privileged`, `cap_add`, host network or host PID namespace is used.

## How the user is told

The store description and the Tips both say that `/DATA/Media/Music` is mounted read-only as
the music library. Access is behind the AppShield single sign-on gate.
