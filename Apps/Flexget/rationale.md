# FlexGet — Rationale

## What exception is requested
The `flexget` service has no `user:`, so the container starts as root, while it mounts the
user folder `/DATA/Downloads` read-write at `/data` (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/flexget`) is built on s6-overlay: its init runs as
root to apply `PUID`/`PGID` to its `abc` user, set the web UI password
(`flexget web passwd "$FG_WEBUI_PASSWORD"`) and take ownership of `/config`, and then starts
FlexGet with `s6-setuidgid abc`. LinuxServer does not list this image among its non-root
images, and `s6-setuidgid` fails without root.

## Mitigations
- FlexGet itself, and therefore every file it writes to `/DATA/Downloads`, runs as
  `PUID:PGID`, the owner of the user's own files.
- The image's init touches `/DATA/Downloads` only with a non-recursive `chown abc:abc /data`
  (the folder is already owned by `PUID:PGID`, which `abc` is).
- No `privileged`, no `cap_add`, no device, no host network, no published port: 5050 is
  reached only through the platform's router, behind FlexGet's own login.
- The Downloads folder is named in the description and tips, so the access is visible before
  install. Memory is capped at 1G.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/data` inside the app folder: downloaded files would then be invisible to the
  user and to the other apps (media servers, download clients) that read `/DATA/Downloads`.

## Data protection
- All of FlexGet's state (config.yml, its database with history, seen entries, series and the
  web UI user) is in `/DATA/AppData/flexget/config`.
- `/DATA/Downloads` holds the user's own files; FlexGet only adds to it.
