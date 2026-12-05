# MySpeed — rationale

## Root container

`myspeed-backend` (`germannewsmaker/myspeed`) runs as the image's default user (root, the
upstream Dockerfile sets no `USER`). Its only bind mount is its own app folder,
`/DATA/AppData/myspeed/data` (rule D1). No privilege, capability or host namespace is added.

## State

All of MySpeed's state is under `/myspeed/data`, which is mapped: the SQLite database
`storage.db` (results, settings, integrations) plus `servers/` and `logs/`. The image also
creates `/myspeed/bin`, where it downloads the Ookla speedtest CLI on first use. That is a
cache it fetches again whenever it is missing, not state.

## `/manifest.json` is served outside the gate, by the app's own router

Browsers fetch a page's `<link rel=manifest>` without credentials, so the SSO cookie never
reaches the gate. The gate answers with a 302 to the login host, the browser blocks that as a
cross-origin redirect, and every load logs a console error (observed on demostaging2).
`/manifest.json` is MySpeed's static PWA metadata (name, colours, icon paths). It says nothing
about the user or the box.

The gate carries **no** `ALLOWED_PATHS`. Instead, `myspeed-router` (nginx, in front of the gate,
as in `Apps/ITTools` and `Apps/Vaultwarden`) has one exact-match `location = /manifest.json`,
proxied to the backend with that fixed URI. nginx resolves dot segments and percent-escapes
before it matches, so `/manifest.json/../api/config` normalises to `/api/config` and goes to the
gate like every other path: `/`, the whole `/api/`, and the gate's own `/AppShield/` endpoints.
