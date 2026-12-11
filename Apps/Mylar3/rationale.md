# Mylar3 — Rationale

## What exception is requested
The `mylar3-backend` service has no `user:`, so the container starts as root, while it mounts the
user folders `/DATA/Media/Comics` (at `/comics`) and `/DATA/Downloads` (at `/downloads`)
read-write (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/mylar3`) is built on s6-overlay. Its init runs as
root to apply `PUID`/`PGID` to its `abc` user, create `/config/mylar` and `/config/scripts`, copy
the post-processing scripts and `chown -R abc:abc /config`. It then starts Mylar3 with
`s6-setuidgid abc`. LinuxServer does not mark this image `nonroot_supported`, so
`user: $PUID:$PGID` is not an option.

## Mitigations
- Mylar3 itself, and so every file it writes to `/DATA/Media/Comics` and `/DATA/Downloads`,
  runs as `abc` = `PUID:PGID`, the owner of the user's own files.
- The image's init touches only `/config` (the app folder). It never chowns the user folders.
- No `privileged`, no `cap_add`, no device, no host network, no published port. 8090 is reached
  only through the AppShield gate, the app's single route.
- Both user folders are named in the description and tips, so the access is visible before
  install. Memory is capped at 1G.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/comics` and `/downloads` inside the app folder: issues would then be invisible to the
  user, to comic readers (Komga, Kavita) and to the download clients that write to
  `/DATA/Downloads`.

## Data protection
- All of Mylar3's state (`mylar/config.ini`, `mylar/mylar.db` with series, issues and history,
  logs, cache, backups and the post-processing scripts) is in `/DATA/AppData/mylar3/config`.
- `/DATA/Media/Comics` and `/DATA/Downloads` hold the user's own files. Mylar3 scans the
  library and moves finished downloads into it.
