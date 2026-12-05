# Music Assistant — Rationale

## What exception is requested

1. The `musicassistant` service runs with **`network_mode: host`**: it shares the host's
   network namespace instead of having its own. It adds no capability, is not privileged,
   and does not use the host PID namespace.
2. It runs as **root** (the image's default) and, besides its own app folder
   `/DATA/AppData/musicassistant/data`, mounts the user folder **`/DATA/Media` read-only** at
   `/media`.

## Why it is necessary

**Host networking.** Music Assistant exists to play music on the speakers in the home, and
every player protocol it speaks needs the LAN directly:

- **Discovery is multicast.** Chromecast, AirPlay and Sonos players are found by
  mDNS/Bonjour, DLNA/UPnP renderers by SSDP. Multicast sent from a container on a Docker
  bridge network never leaves that bridge, so no player would ever appear.
- **Players pull the audio from the server.** A player is handed a URL on Music Assistant's
  stream server (port 8097) at the address Music Assistant advertises. From a bridge network
  that is the container's private address, which no speaker can reach. Squeezebox
  (slimproto), AirPlay and Snapcast also open connections back to the server on ports of
  their own.

Music Assistant's own installation documentation requires host networking for these reasons.

**`/DATA/Media` read-only, as root.** Playing the user's own music files is one of the main
uses of the app (its *Filesystem (local disk)* provider). The mount is read-only, so the root
user in the container cannot change, add or delete anything there; it only reads the files
the user already keeps in their media folder. The mount is named in the store description
and in the Tips.

## Mitigations

- **The web UI and API are not on the LAN or public interfaces.** The seeded
  `settings.json` (`seed/data/settings.json.tmpl`, written only when absent) sets the
  webserver's `bind_ip` to `172.17.0.1`, the address of Docker's default bridge, which is
  what `host-gateway` resolves to. Port 8095 is therefore reachable only from containers on
  the box, and the app is reached through `musicassistant-router`, an nginx service on the
  shared network that is the app's only route (the same pattern as `Apps/HomeBridge`). On a
  box whose Docker bridge uses another address, Music Assistant falls back to listening on
  all interfaces, and the router still reaches it through `host-gateway`; the login below
  still applies. The same file sets `base_url` to the app's HTTPS address
  (`${APP_URL}`), so links and music-service sign-in callbacks point at it.
- **The UI has a mandatory login.** The first visit runs Music Assistant's setup page, which
  creates the administrator; it accepts the first account only, and only within 15 minutes
  of the server starting. Once that account exists every UI, websocket and API request needs
  a login, and further users are added by an administrator.
- **What is listening on the host:** the stream server (8097/tcp, serving the audio of the
  current queue to players), and the player protocols of enabled player providers
  (e.g. slimproto 3483/tcp, Sendspin, AirPlay/RAOP) plus mDNS/SSDP. These carry audio and
  player control for the speakers on the LAN, not the library, settings or accounts.
- No `privileged`, no `cap_add` (the `SYS_ADMIN`/`DAC_READ_SEARCH` some listings add exist
  only to mount SMB/NFS shares inside the container; this listing does not grant them, so
  that optional provider feature is unavailable and local music comes from `/DATA/Media`).

## Alternatives considered

- **Bridge network with routes only:** the UI and the in-browser player work, but no speaker
  is ever discovered or able to fetch a stream, so the app could not do its main job.
- **Publishing the stream port only:** players would still not be discovered, and the
  advertised stream address would be the container's private one.

## Data protection

All state (settings, users, provider credentials, library and cache databases, artwork)
lives under `/DATA/AppData/musicassistant/data`, which is archived on uninstall and restored
with the app. `/DATA/Media` is only read.
