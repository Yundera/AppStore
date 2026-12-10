# Emby — Rationale

## What exception is requested
The `emby` service has no `user:`, so the container starts as root, while it mounts user
media folders (`/DATA/Media/Movies`, `/DATA/Media/TV Shows`, `/DATA/Media/Music`) read-write
(rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/emby`) is built on s6-overlay: its init runs as
root to apply `PUID`/`PGID` to its `abc` user and take ownership of `/config`, and then starts
Emby with `s6-setuidgid abc`. The image does not support being started as a non-root user
(LinuxServer does not list it among its non-root images, and `s6-setuidgid` fails without
root). Emby itself, and therefore every file it reads or writes in the media folders, runs as
`PUID:PGID`, the same owner as the user's own files.

## Mitigations
- Emby runs as `PUID:PGID`; only the image's init runs as root, and it touches `/config` only.
- No `privileged`, no `cap_add`, no device mapped, no host network: `/dev/dri` (hardware
  transcoding) and `/opt/vc/lib` (Raspberry Pi OpenMAX libraries, outside `/DATA`), both
  optional in LinuxServer's documentation, are deliberately not mapped. Emby transcodes in
  software; a user with a GPU can add the device locally.
- No published port: 8096 is reached only through the platform's router, and 8920 (Emby's
  own HTTPS) is not used.
- The media folders are named in the description, so the access is visible before install.
- Memory is capped at 2G.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot start, so the container exits.
- Read-only media mounts: Emby deletes media from the library when the user asks it to, and
  can save artwork and `.nfo` files next to the media. Read-only would break those features,
  and the folders already belong to `PUID:PGID`, which Emby runs as.

## Data protection
- All of Emby's state (settings, users, the library database, metadata) is in
  `/DATA/AppData/emby/config`.
- The media folders hold the user's own files; Emby indexes and streams them.
