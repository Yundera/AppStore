# EtherCalc — rationale

## Login: the AppShield gate, not EtherCalc's own options

EtherCalc has no login of its own. By design anyone who knows a sheet's address can read, edit
and delete it. Its optional `ETHERCALC_KEY` only splits per-room edit links from read-only ones,
and `ETHERCALC_AUTH` (passkeys) adds opt-in private rooms beside anonymous ones; neither keeps a
stranger from creating or opening sheets. So the whole app, including the REST API (`/_/…`) and
the sheets' websockets (`/_ws/…`), sits behind the AppShield gate, and neither option is set.

`ethercalc-backend` is on the app's own network only, publishes no port and is no route's
service. The only paths that reach it without the gate are the one named in the next section and
the router's own `/_router/health`, which nginx answers itself.

## `/manifest.json` is served outside the gate, by the app's own router

EtherCalc's page (`index.html`, served at `/` and at every sheet's address) links
`<link rel="manifest" href="./manifest.json">` with no `crossorigin` attribute, so browsers
fetch it without credentials and the SSO cookie never reaches the gate: it would answer with a
redirect to the login host, which the browser blocks as a cross-origin redirect, logging a console
error on every load. `/manifest.json` is static PWA metadata (app name, theme colour, one icon
path) and carries nothing about the user or the sheets.

The gate carries **no** `ALLOWED_PATHS` (AppShield matches an exempt path as a raw prefix and
forwards it un-normalised). Instead `ethercalc-router` (nginx, in front of the gate, as in
`Apps/Excalidraw` and `Apps/Vaultwarden`) has one exact-match `location = /manifest.json`,
proxied to the backend with that fixed URI. nginx resolves dot segments and percent-escapes
before matching, so a path such as `/manifest.json/../budget` normalises to `/budget` and goes to
the gate like every other path. EtherCalc registers `/manifest.json` as a static asset ahead of
its `/:room` route, so the bypass can never reach a sheet named `manifest.json`. This is not a
machine-client path, so `OAUTH_RESOURCE` does not apply; adding `crossorigin="use-credentials"`
to the link would need a change to EtherCalc's HTML, which a listing cannot make.

## Missing translations answered with English, through the gate

A sheet loads `/l10n/<navigator.language>.json` and falls back to `/l10n/en.json` on an error.
EtherCalc ships only `en`, `de`, `fr`, `es-ES`, `ru-RU`, `zh-CN` and `zh-TW`, so a browser in any
other language (Korean, Japanese, Portuguese, …) logs a 404 on every sheet before the fallback
runs. The router's `location /l10n/` still proxies to the gate; it only replaces a 404 from it
with an internal redirect to `/l10n/en.json` (not recursive: a second 404 is returned as is). The
browser then gets the English strings at once, as it would have after the fallback.

## Websocket `Origin` normalised by the router, after its own same-origin check

A sheet edits through a websocket at `/_ws/<room>`. EtherCalc's worker accepts the handshake only
when `Origin` equals `ETHERCALC_ORIGIN`, or, unset, the origin of the request URL as it sees it.
TLS ends at the platform's proxy and the gate forwards `Host` lowercased and port-stripped, so the
worker sees `http://<host>` while the browser sends `https://<host>`: every handshake got 403.
`ETHERCALC_ORIGIN` holds one origin only, and the app is served at several addresses (the
primary one, the dash form, sslip/IP forms), so it stays unset.

Instead `ethercalc-router` has a `location /_ws/` that does the check itself and then states the
origin the worker expects:

- a `map` sets `$ws_same_origin` to 1 only when the browser's `Origin` equals this request's own
  public origin (`X-Forwarded-Proto` from the platform's proxy, plus the `Host` the browser
  sent); anything else, a missing `Origin` included, is answered 403 by the router;
- only then is `Origin` replaced by `http://$host` (lowercased, port-stripped: what the gate
  passes on as `Host`), so the worker's own comparison holds on every address.

This keeps the protection the worker's check exists for: a page on another site cannot open a
sheet's websocket with the user's gate cookie, because its `Origin` is not the address it
connects to and the router refuses it before the rewrite. The rewrite only turns an origin
already proven to be this address's own into the form the worker compares against. The gate does
not read `Origin`, and the location repeats every server-level `proxy_set_header` (a
`proxy_set_header` in a location drops the inherited ones).

## Root container start, unprivileged server

`ethercalc-backend` has no `user:`. The image deliberately has no `USER` directive: its entrypoint
starts as root only to create `/data/do` and, if it is not yet owned by the image's `bun` user
(uid 1000), re-own the data folder; it then drops to `bun` with `setpriv` before starting the
server, and refuses to run the server as root. The container touches only its own app folder
(`/DATA/AppData/ethercalc/data`). Both `data` and `data/do` are declared under `folders` with
owner `1000:1000`, so on a box the entrypoint finds nothing to re-own. No privilege, capability or
host namespace is added. The gate (uid 65534) and the router (the official nginx image) touch no
user folder either.

## Persistence

Since its 2026 rewrite EtherCalc runs on workerd and needs no Redis: every sheet is a Durable
Object whose storage is a SQLite file under `/data/do/`, bind-mounted from
`/DATA/AppData/ethercalc/data`. `ETHERCALC_EXPIRE` is unset, so idle sheets are never pruned. The
gate's sessions are in `/DATA/AppData/ethercalc/gate`.
