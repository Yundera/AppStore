# Anna's Torrents — Rationale

## What deviation / exception is being requested
Two things:

1. The backend runs with `BEHIND_AUTH_GATE=1`: it has no login of its own and
   relies on the AppShield gate for authentication.
2. `ALLOWED_PATHS` exempts four prefixes from the gate (`view`, `api/public/`,
   `app.css`, `app.js`), so the read-only impact page `/view` is public.

## Why it is necessary

### No login of its own behind the gate
The app's only built-in protection is a static `API_TOKEN` that each user must
paste into the browser once. Behind the gate that is a second prompt for the same
person, with a secret Maison would have to show and the user would have to carry
between browsers; it protects nothing the gate does not already. The backend is on
an app-private network that only its gate joins, and publishes no web port
(6881 carries BitTorrent only). The backend still refuses state-changing requests
a browser sends from another site (`Sec-Fetch-Site`, else `Origin`), so a signed-in
session cannot be driven by a malicious page. Same trade as `Apps/ConvertX`
(`ALLOW_UNAUTHENTICATED=true`) and `Apps/FileBrowser` (`noauth`).

### A public `/view`
`/view` is what the app's share buttons link to: "I'm seeding N TB of Anna's
Archive". Behind an unqualified gate every visitor gets the sign-in page and the
feature is dead. The page is served in view mode (no controls), and its data comes
only from `/api/public/*`, a redacted snapshot: contribution figures, rates and
torrent/peer counts, with no paths, names, infohashes, settings or disk capacity.
Same pattern as `Apps/FileBrowser`'s public share pages (`share/,api/public/,static/`).

## What stays protected
Everything else: the dashboard (`/`), the private API (`/api/status`,
`/api/events`, `/api/controls/*`, `/api/provision`, `/api/contribution`,
`/api/settings`, `/api/space/*`, `/api/torrents/*`), and `/docs`. Since the gate is
the private API's only authentication, no prefix under `/api/` other than
`api/public/` may ever be added to `ALLOWED_PATHS`.
