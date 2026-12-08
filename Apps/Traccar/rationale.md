# Traccar — rationale

## Published device ports (`no-published-web-port`, `requires-public-ip`)

GPS trackers report to Traccar over raw TCP/UDP, one port per protocol, and dial the box
directly; an HTTP proxy cannot carry them. The listing publishes Traccar's protocol ports
5001-5150 on TCP and UDP, the range the upstream Docker instructions publish, except the
ports whose protocol is HTTP-based (5028 mta6, 5055 osmand, 5059 piligrim, 5099 pathaway,
5139 dmthttp, 5144 owntracks, 5149 flespi), so no HTTP listener is published. The web UI
(8082) is reached only through its route. OsmAnd, the protocol of the Traccar Client phone
app, gets a second route (`traccar-osmand`, upstream 5055) so phones report over HTTPS.
Because trackers must reach the box from the internet, the app declares
`requires: [public-ip]` and keeps the `needs-public-ip` tag.

## Login (`auth-default`)

Traccar's own onboarding: while no account exists, the web UI opens on **Register** and the
first account created becomes the administrator. The server's `registration` setting is
off by default (Traccar's schema), so once that account exists any further sign-up is refused
with "Registration disabled" and a fresh session lands on the login page. Users are then
added by the administrator.

## Web UI needs WebGL2

Traccar's web UI draws its map with MapLibre GL, which requires WebGL2; it creates the map
when the page loads. Every current desktop and mobile browser has WebGL2. A browser with
WebGL disabled (some headless test browsers) shows a blank page and logs
`GPUInitializationError: WebGL2 is required to display this map`; that is the browser, not
the server, which keeps answering normally (`/api/server`, `/api/session`).

Before anyone is signed in, the web UI checks for a session with `GET /api/session`, which
Traccar answers 404 when there is none; the browser logs that as one failed resource load on
the login and register pages. It is how upstream detects a signed-out visitor (the page then
shows the login form) and goes away once signed in; nothing in a listing can change it.

## Container user

The image runs as root (no `USER`) and only touches its own folder,
`/DATA/AppData/traccar/` (`data` = H2 database, `media` = device photos, `logs`).
