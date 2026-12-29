# RawTherapee — Rationale

## What deviation is being requested

The backend (`lscr.io/linuxserver/rawtherapee`) bind-mounts the box's shared photo folder,
`/DATA/Gallery`, **read-write** at the desktop user's `~/Gallery` (`/config/Gallery`), and it has
no `user:`: like every linuxserver.io image, its s6 init starts as root.

## Why it is necessary

RawTherapee is a raw photo processor; the user's photos are what it works on. Mounting only an
empty folder of its own would leave nothing to develop. The mount is writable because that is how
RawTherapee works: it stores each picture's edits as a `.pp3` processing profile beside the
picture, and the user exports the developed JPEG/TIFF/PNG beside the original, where the user's
other apps (galleries, sync) find it. RawTherapee is non-destructive and never rewrites
an original file. The other user folders, other apps' data (`/DATA/AppData`) and `/DATA` as a
whole are **not** mounted.

The root start is the image's own design (permission rule D3): s6 runs as root only to create
the desktop user with `PUID`/`PGID` and to own `/config`, then runs the desktop and RawTherapee as
that user, so everything written to the Gallery is owned by `PUID:PGID`. No `privileged`,
`cap_add`, host network or host PID namespace is used.

## How the user is told

The store description and the Tips both say that `/DATA/Gallery` is mounted read-write as the
picture folder, and what RawTherapee writes there. Access is behind the AppShield single sign-on
gate.
