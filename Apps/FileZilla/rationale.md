# FileZilla — Rationale

## What deviation is being requested

The backend (`lscr.io/linuxserver/filezilla`) bind-mounts the four user folders
`/DATA/Documents`, `/DATA/Downloads`, `/DATA/Gallery` and `/DATA/Media` **read-write** (under
`/data` in the container), and it has no `user:`: like every linuxserver.io image, its s6 init
starts as root.

## Why it is necessary

FileZilla is a file-transfer client: its local side is where files are uploaded from and
downloaded to, so it needs the user's files. Mounting only an empty folder of its own would leave
nothing to upload and would hide every download from the user's other apps. Other apps' data (`/DATA/AppData`)
and `/DATA` as a whole are deliberately **not** mounted.

The root start is the image's own design (permission rule D3): s6 runs as root only to create
the desktop user with `PUID`/`PGID` and to own `/config`, then runs the desktop and FileZilla
as that user. Every file it creates in the user folders is owned by `$PUID:$PGID`,
the same owner as files created by the dashboard. No `privileged`, `cap_add`, host network or
host PID namespace is used.

## How the user is told

The store description and the Tips both say that Documents, Downloads, Gallery and Media are
mounted read-write and that anyone who can open the app can change or delete them. Access is
behind the AppShield single sign-on gate.
