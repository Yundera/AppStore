# DbGate — rationale

## Root container, own app folder only

`dbgate-backend` (`dbgate/dbgate`) runs as the image's default user, root, and keeps all of
its state in `/root/.dbgate` (saved connections, settings, query files, archives). That path
is bind-mounted from `/DATA/AppData/dbgate/data`, its own app folder, and nothing else is
mounted (rule D1). No privilege, capability or host namespace is added.

## Login: the AppShield gate, not DbGate's own

DbGate's built-in login (`LOGIN` / `PASSWORD` environment variables) is off by default. The
listing puts the AppShield SSO gate in front instead, so the app is behind the box's account
from the first start; the gate's break-glass password is generated per app
(`APPSHIELD_PASSWORD`) and shown under **Credentials**. The backend is on the app's own
network only, so nothing reaches it without passing the gate (or the router's single manifest
location below).

## `/manifest.json` is served outside the gate, by the app's own router

DbGate's `index.html` links `<link rel="manifest" href="manifest.json">` without
`crossorigin="use-credentials"`. Browsers fetch a manifest without credentials, so the SSO
cookie never reaches the gate: it answers with a 302 to the login host, which the browser
blocks as a cross-origin redirect, logging two console errors on every load (observed on
demostaging1 with the gate alone). `/manifest.json` is static PWA metadata (name, colours,
icon paths) and carries nothing about the user or the databases.

The gate carries **no** `ALLOWED_PATHS`: AppShield matches an exempt path as a raw prefix and
forwards it un-normalised. Instead `dbgate-router` (nginx, in front of the gate, as in
`Apps/ITTools` and `Apps/Vaultwarden`) has one exact-match `location = /manifest.json`,
proxied to the backend with that fixed URI. nginx resolves dot segments and percent-escapes
before matching, so `/manifest.json/../connections/list` normalises to `/connections/list` and
goes to the gate like every other path, the gate's own `/AppShield/` endpoints included. The
router also disables buffering and raises timeouts for DbGate's server-sent event stream
(`/stream`), long-running queries and large imports and exports.

## `/cloud/content-list` is answered by the router

DbGate's web UI loads the private-cloud folder list (`POST /cloud/content-list`) on every
start, from the database widget, whether or not the server allows private cloud. The Docker
edition refuses it (`DBGM-00000 Private cloud is not enabled on this server`, a 403 and an
error toast on first load) unless the undocumented `ALLOW_DBGATE_PRIVATE_CLOUD` is set, and
that switch would add a DbGate Cloud sign-in shared by every user of the server. Instead the
router answers that one exact path with `[]`, the empty list the backend itself returns when
private cloud is enabled and nobody has signed in (`packages/api/src/controllers/cloud.js`,
`contentList`). It is a fixed constant answered by nginx: it reads nothing, reaches neither
the gate nor the backend, and no other path matches it.

## `/build/keybinding-null.js` is answered by the router

Until a user picks an editor keybinding in Settings, DbGate's SQL editor calls
`editor.setKeyboardHandler('ace/keyboard/' + null)` (`packages/web/src/query/AceEditor.svelte`),
so Ace loads `build/keybinding-null.js`, a file the image does not ship. The backend answers
any unknown path with `401 missing authorization header`, which the browser logs as a console
error the first time a query tab opens. The router answers that exact path with a one-line Ace
module whose `handler` is `null`, which is what Ace uses for its default keyboard, so the
editor behaves exactly as upstream intends and nothing is logged. Like the stub above, it is a
constant served by nginx and reaches nothing behind the gate.

## Private network

The backend is not on the shared `pcs` network: it would be reachable there by other apps
without the gate. Outbound connections to database servers on the LAN or the internet work
from the app network; a database of another app on this box is reached through the port that
app publishes, as the tips say.
