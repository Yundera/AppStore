# pyLoad — Rationale

## What exception is requested
The `pyload-backend` service has no `user:`, so the container starts as root, while it mounts the
user folder `/DATA/Downloads` (at `/downloads`) read-write (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/pyload-ng`) is built on s6-overlay. Its init runs as
root to apply `PUID`/`PGID` to its `abc` user, copy the default `pyload.cfg` if absent and
`chown -R abc:abc /config`. It then starts pyLoad with `s6-setuidgid abc`. LinuxServer does not
mark this image as supporting a non-root `user:`, so `user: $PUID:$PGID` is not an option.

## Mitigations
- pyLoad itself, and so every file it writes to `/DATA/Downloads`, runs as `abc` = `PUID:PGID`,
  the owner of the user's own files.
- Besides `/config` (the app folder), the image's init only re-owns the top of `/downloads` to
  `abc` (not recursive), which is the user's own folder and already theirs.
- No `privileged`, no `cap_add`, no device, no host network, no published port. 8000 is reached
  only through the AppShield gate, the app's single route; the backend sits on the app's own
  network only.
- `/DATA/Downloads` is named in the description and tips, so the access is visible before
  install. Memory is capped at 1G.

## Login
The AppShield gate is the login. pyLoad's own login has a fixed upstream default user and
password and no documented setting to choose another at install, so the seeded `pyload.cfg`
turns on pyLoad's documented `webui.autologin` ("Skip login if single user") instead of putting
a well-known password in front of the app. The backend is unreachable except through the gate.

## Path open past the gate
`ALLOWED_PATHS: "manifest.json"` lets the browser's cookie-less fetch of pyLoad's web-app manifest
through. Without it the gate redirects it to the SSO and the browser logs a CORS error on every
page. The manifest is static JSON (app name, colours, an icon path) with nothing private in it;
every other path, the API and `/json/*` included, stays behind the gate.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/downloads` inside the app folder: downloads would then be invisible to the user and
  to other apps that read `/DATA/Downloads`.

## Data protection
- All of pyLoad's state (`settings/pyload.cfg`, `data/pyload.db` with users, packages, links and
  hoster accounts, plugin settings and logs) is in `/DATA/AppData/pyload/config`.
- `/DATA/Downloads` holds the user's downloaded files.
