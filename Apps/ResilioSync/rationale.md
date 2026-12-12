# Resilio Sync — Rationale

## What exception is requested
The `resiliosync` service has no `user:`, so the container starts as root, while it mounts the
user folder `/DATA/Documents/ResilioSync` (at `/sync`) read-write (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/resilio-sync`) is built on s6-overlay. Its init runs
as root to apply `PUID`/`PGID` to its `abc` user, copy the default `sync.conf` when none exists,
`chown -R abc:abc /config` and `chown abc:abc /sync` (the folder itself, not its contents). It
then starts `rslsync` with `s6-setuidgid abc`. LinuxServer does not mark this image
`nonroot_supported`, so `user: $PUID:$PGID` is not an option.

## Mitigations
- Resilio Sync itself, and so every file it writes to `/DATA/Documents/ResilioSync`, runs as
  `abc` = `PUID:PGID`, the owner of the user's own files.
- The image's init touches only `/config` (the app folder) recursively; on `/sync` it re-owns the
  top directory only, which `x-compose-app.folders` already gives to `PUID:PGID`.
- No `privileged`, no `cap_add`, no device, no host network, no published port. The web UI on
  8888 is reached only through `resiliosync-router` (the route's service) and asks for Resilio
  Sync's own login. The backend is on the app's own network only.
- The user folder is named in the description and tips, so the access is visible before
  install. Memory is capped at 1G.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/sync` inside the app folder: synced files would then be invisible to the user and
  to the other apps on the box.

## Data protection
- All of Resilio Sync's state (`sync.conf`, the device identity and licence, the folder list
  and the per-folder databases) is in `/DATA/AppData/resiliosync/config`.
- `/DATA/Documents/ResilioSync` holds the user's synced files.

## The router (`resiliosync-router`)
Until a licence is applied, Resilio Sync has no "master folder", and `rslsync` answers two calls
its own web UI makes right after the Welcome step, `GET /gui/?action=mdlocalstorage` and
`?action=getmfdevices`, with HTTP 500 (`No master folder` / `Master folder not present`). The web
UI's code already treats that as empty: it maps the `getmfdevices` 500 to an empty device list,
and an `mdlocalstorage` reply with no value to `{}`. The browser still logs each one as a failed
request, which is a first-party error on first use (`clean-boot`).

The router passes every request through unchanged. For those two actions only, it replaces a 500
from the backend with the empty answer the UI already falls back to (`{"value":[]}` and
`{"value":""}`, HTTP 200). Once a licence has created the master folder, the real answers pass
through, and so does the login's 401. Nothing about Resilio Sync itself is patched.
