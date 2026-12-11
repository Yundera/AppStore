# Headphones — Rationale

## What exception is requested
The `headphones` service has no `user:`, so the container starts as root, while it mounts the
user folders `/DATA/Media/Music` (at `/music`) and `/DATA/Downloads` (at `/downloads`)
read-write (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/headphones`) is built on s6-overlay: its init runs
as root to apply `PUID`/`PGID` to its `abc` user, copy a default `config.ini` if none exists
and `chown -R abc:abc /config`, and then starts Headphones with `s6-setuidgid abc`. This image
predates LinuxServer's non-root support and `s6-setuidgid` fails without root.

## Mitigations
- Headphones itself, and therefore every file it writes to `/DATA/Media/Music` and
  `/DATA/Downloads`, runs as `abc` = `PUID:PGID`, the owner of the user's own files.
- The image's init touches only `/config` (the app folder); it never chowns the user folders.
- No `privileged`, no `cap_add`, no device, no host network, no published port: 8181 is reached
  only through the platform's router, behind Headphones' own password login.
- Both user folders are named in the description and tips, so the access is visible before
  install. Memory is capped at 512M.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/music` and `/downloads` inside the app folder: albums would then be invisible to the
  user, to media servers (Jellyfin) and to the download clients that write to `/DATA/Downloads`.

## Data protection
- All of Headphones' state (`config.ini` with the login, `headphones.db` with artists, albums
  and history, logs and the artwork cache) is in `/DATA/AppData/headphones/config`.
- `/DATA/Media/Music` and `/DATA/Downloads` hold the user's own files; Headphones scans the
  library and moves finished downloads into it.

## Images
- LinuxServer deprecated this image in October 2023; `a78f38c1-ls156` is its final build and
  still the digest `latest` points to. It is published for amd64 and arm64. The listing
  states this in the description and tips.
