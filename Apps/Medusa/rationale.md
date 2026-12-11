# Medusa — Rationale

## What exception is requested
The `medusa-backend` service has no `user:`, so the container starts as root, while it mounts the
user folders `/DATA/Media/TV Shows` (at `/tv`) and `/DATA/Downloads` (at `/downloads`)
read-write (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/medusa`) is built on s6-overlay. Its init runs as
root to apply `PUID`/`PGID` to its `abc` user, link `Session.cfg` into `/app/medusa` and
`chown -R abc:abc /config`. It then starts Medusa with `s6-setuidgid abc`. LinuxServer marks this
image `nonroot_supported: false`, so `user: $PUID:$PGID` is not an option.

## Mitigations
- Medusa itself, and so every file it writes to `/DATA/Media/TV Shows` and `/DATA/Downloads`,
  runs as `abc` = `PUID:PGID`, the owner of the user's own files.
- The image's init touches only `/config` (the app folder). It never chowns the user folders.
- No `privileged`, no `cap_add`, no device, no host network, no published port. 8081 is reached
  only through the AppShield gate, the app's single route.
- Both user folders are named in the description and tips, so the access is visible before
  install. Memory is capped at 1G.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/tv` and `/downloads` inside the app folder: episodes would then be invisible to the
  user, to media servers (Jellyfin) and to the download clients that write to `/DATA/Downloads`.

## Data protection
- All of Medusa's state (`config.ini`, `main.db` with shows, episodes and history, `cache.db`,
  `failed.db`, logs and the image cache) is in `/DATA/AppData/medusa/config`.
- `/DATA/Media/TV Shows` and `/DATA/Downloads` hold the user's own files. Medusa scans the
  library and moves finished downloads into it.
