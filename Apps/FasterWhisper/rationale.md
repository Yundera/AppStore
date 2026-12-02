# Faster Whisper — rationale

## No login on the Wyoming listener (`auth-default`, `network-isolation`)

Faster Whisper is a **service app**: it speaks the Wyoming protocol, raw TCP on port 10300,
and has no web UI. Wyoming has no authentication of any kind — neither the upstream
`wyoming-faster-whisper` server nor Home Assistant's Wyoming integration has a credential to
set — so there is no login this listing could turn on.

What the listing does instead:

- **No port is published.** The compose has no `ports:`, so as shipped nothing outside the
  PCS can reach the service.
- **It sits on the shared network (`pcs`) only so that other apps on the box can use it**
  (`tcp://fasterwhisper:10300`, e.g. a Home Assistant container on the same PCS). That is the
  only consumer it has, so it is the one network it needs.
- Reaching it from another machine is the owner's explicit choice: the tips explain how to
  publish 10300 on a VPN or LAN address through the app's Config → Compose → Ports, and warn
  against `0.0.0.0`.

What an unauthenticated caller can do with it is limited to submitting audio and receiving a
transcript: the protocol has no file, config or admin operations.

## Root at start (`permissions`, rule D1)

The image is a LinuxServer.io image: s6 starts as root, chowns `/config` to `PUID:PGID` and
runs the server as that user. The only bind mount is the app's own
`/DATA/AppData/fasterwhisper/config`. No user folder, nothing outside `/DATA`, no capabilities.
