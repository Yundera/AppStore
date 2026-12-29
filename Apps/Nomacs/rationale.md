# nomacs — Rationale

## What deviation is being requested

The backend (`lscr.io/linuxserver/nomacs`) bind-mounts the box's shared photo folder,
`/DATA/Gallery`, **read-only** at the desktop user's `~/Gallery` (`/config/Gallery`), and it has
no `user:`: like every linuxserver.io image, its s6 init starts as root.

## Why it is necessary

nomacs is an image viewer; the user's photos are what it shows. Mounting only an empty folder of
its own would leave nothing to view. The mount is read-only: nomacs can browse and open the
pictures but cannot change, overwrite or delete them; an edited picture is saved as a new file in
the app's own folder. The other user folders, other apps' data (`/DATA/AppData`) and `/DATA` as a
whole are **not** mounted.

The root start is the image's own design (permission rule D3): s6 runs as root only to create
the desktop user with `PUID`/`PGID` and to own `/config`, then runs the desktop and nomacs as
that user. No `privileged`, `cap_add`, host network or host PID namespace is used.

## How the user is told

The store description and the Tips both say that `/DATA/Gallery` is mounted read-only as the
picture folder. Access is behind the AppShield single sign-on gate.
