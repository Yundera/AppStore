# PairDrop — Rationale

## `ALLOWED_PATHS: "manifest.json"` on the AppShield gate

PairDrop's page links a web app manifest (`<link rel="manifest" href="manifest.json">`).
Browsers fetch a manifest without credentials, so the SSO cookie never reaches the gate: it
would answer with a 302 to the login host, which the browser then blocks as a cross-origin
redirect, logging a console error on every page load.

`/manifest.json` is a static file shipped in the image: the app name, theme colours, and the
file names of its icons and store screenshots. It carries nothing about the user, their devices
or anything they send, so it is exempted from the gate. The match is per path segment: `/`, the
signalling websocket (`/server`), `/config` and every other path stay behind the SSO login. It
is not a machine-client path, so `OAUTH_RESOURCE` (Bearer tokens) does not apply. The other
remedy, `crossorigin="use-credentials"` on the link, is in PairDrop's `index.html` and not
something the listing can change.

## `RTC_CONFIG`: STUN servers given as IPv4 addresses

PairDrop's server hands browsers its WebRTC configuration. Upstream's default is one STUN
server by host name (`stun:stun.l.google.com:19302`). On a client with an IPv6 interface but
no IPv6 route, Chrome reports `icecandidateerror` 701 ("STUN host lookup received error") for
the IPv6 half of that lookup each time two devices connect, and PairDrop prints it as a
console error. Every STUN server named by host name does the same.

So the listing ships its own `RTC_CONFIG` inline (top-level `configs: pairdrop-rtc`, mounted
read-only at `/rtc_config.json`, the variable LinuxServer documents for it). It lists the same
public STUN service as IPv4 addresses, Google's `74.125.250.129:19302` and Cloudflare's
`162.159.207.0:3478`. An address needs no lookup, so nothing fails. Two providers keep peer
discovery across networks working (paired devices, public rooms) if one address moves.
Devices on the same network connect directly whether or not STUN answers.
