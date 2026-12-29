# NZBHydra2 — Rationale

## What exception is requested
The `nzbhydra2-backend` service has no `user:`, so the container starts as root, while it mounts
the user folder `/DATA/Downloads` (at `/downloads`) read-write (rule D3).

## Why it is necessary
The LinuxServer image (`lscr.io/linuxserver/nzbhydra2`) is built on s6-overlay. Its init runs as
root to apply `PUID`/`PGID` to its `abc` user, copy the default `nzbhydra.yml` into `/config` and
`chown -R abc:abc /config`. It then starts NZBHydra2 with `s6-setuidgid abc`. LinuxServer does not
mark this image `nonroot_supported`, so `user: $PUID:$PGID` is not an option.

## Mitigations
- NZBHydra2 itself, and so every `.nzb` file it writes to `/DATA/Downloads`, runs as `abc` =
  `PUID:PGID`, the owner of the user's own files.
- The image's init touches only `/config` (the app folder). It never chowns `/downloads`.
- No `privileged`, no `cap_add`, no device, no host network, no published port. 5076 is reached
  from the internet only through the AppShield gate, the app's single route.
- `/DATA/Downloads` is named in the description and tips, so the access is visible before
  install. Memory is capped at 1G.

## Alternatives considered
- `user: $PUID:$PGID`: the s6 init cannot drop privileges, so the container does not start.
- Keeping `/downloads` inside the app folder: NZBs saved to the black hole would then be invisible
  to the user and to SABnzbd/NZBGet, which watch `/DATA/Downloads`.

## Data protection
- All of NZBHydra2's state (`nzbhydra.yml` with indexers, downloaders and the API key, the
  `database/` H2 store with search and download history, logs) is in
  `/DATA/AppData/nzbhydra2/config`.
- `/DATA/Downloads` holds the user's own files; NZBHydra2 only adds `.nzb` files there on request.
