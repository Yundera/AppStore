# VLC — Rationale

## What deviation is being requested

The backend (`lscr.io/linuxserver/vlc`) bind-mounts the box's shared Media folder,
`/DATA/Media`, **read-only** at the desktop user's `~/Media` (`/config/Media`), and it has
no `user:`: like every linuxserver.io image, its s6 init starts as root.

## Why it is necessary

VLC is a media player; the user's videos and music are what it plays. Mounting only an
empty folder of its own would leave nothing to play. The mount is read-only: VLC can list
and play the files but cannot change or delete them. The other user folders (Documents,
Downloads, Gallery), other apps' data (`/DATA/AppData`) and `/DATA` as a whole are **not**
mounted.

The root start is the image's own design (permission rule D3): s6 runs as root only to create
the desktop user with `PUID`/`PGID` and to own `/config`, then runs the desktop and VLC as
that user. No `privileged`, `cap_add`, host network or host PID namespace is used.

## How the user is told

The store description and the Tips both say that `/DATA/Media` is mounted read-only as the
media library. Access is behind the AppShield single sign-on gate.
