# VERT — rationale

## No data volume

`vert-backend` (`ghcr.io/vert-sh/vert`) is a static SvelteKit build served by nginx. Image,
audio and document conversions run in the browser (WebAssembly in web workers); the server
stores nothing and receives none of the files a user converts. What a user would expect to
persist (settings, theme, language) is kept in the browser's `localStorage`, on the user's
device, not in the container. There is therefore no state location to map. The only folder
under `/DATA/AppData/vert/` is the AppShield gate's own `gate/` (its sessions).

## Container user

`vert-backend` runs as the image's default user (root, the stock `nginx` image, whose workers
drop to uid 101) and touches no host path at all: it has no bind mount. No privilege,
capability or host namespace is added (rule D1).

## Image tag

VERT publishes no release tags, only a tag per commit (`sha-<commit>`) plus the floating
`latest` / `main`. The listing pins `sha-9d2c9d8`, the commit `latest` pointed at when it
was written; its image index carries `linux/amd64` and `linux/arm64`.

## Video conversion uses an outside server

Most video conversions run in the browser, but some need a separate conversion server,
`vertd`. The published image is built with the VERT project's public instance
(`https://vertd.vert.sh`) as its default, so a video file converted that way is uploaded
to that server. This is upstream behaviour, chosen at the image's build time, and
the listing cannot change it without building its own image. It is disclosed in the
description and the tips, and a user can point VERT at a `vertd` of their own under
Settings > Video conversion server. Images, audio and documents always stay on the user's device.

## Login

VERT has no login of its own, so it sits behind the AppShield gate (`vert`): platform SSO
where the box has it, the generated `APPSHIELD_PASSWORD` otherwise. The backend is on the
app's own network only and publishes no port.

## `/manifest.json` is served outside the gate, by the app's own router

- VERT's page links `<link rel="manifest" href="/manifest.json">` with no `crossorigin`
  attribute, so browsers fetch it without credentials and the SSO cookie never reaches the
  gate: the gate would answer with a redirect to the login host, and the browser would log
  a CORS error on a user's first visit.
- The manifest is static PWA metadata (app name, theme colour, icon paths), identical for
  every visitor, and carries nothing about the user.
- The gate carries **no** `ALLOWED_PATHS` (AppShield matches an exempt path as a raw prefix
  and forwards it un-normalised). Instead `vert-router` (nginx, in front of the gate, as in
  `Apps/ConvertX`) has one exact-match `location = /manifest.json`, GET only, proxied to the
  backend with that fixed URI. nginx resolves dot segments and percent-escapes before
  matching, so a path such as `/manifest.json/../settings` normalises to `/settings` and goes
  to the gate like every other path. This is not a machine-client path, so `OAUTH_RESOURCE`
  does not apply.

## The router sends the cross-origin isolation headers

VERT's converters need `SharedArrayBuffer`, so the page must be cross-origin isolated
(`Cross-Origin-Opener-Policy: same-origin`, `Cross-Origin-Embedder-Policy: require-corp`).
Upstream adds both from its service worker, which works only once the worker controls the
page. On a first visit the worker claims the page while it is already loaded without them, and
VERT shows a "Cross-origin isolation is not enabled" error until the user reloads.
`vert-router` sends the same two headers the service worker sets, so the first load is
already isolated. They change nothing for later loads, where the worker sets them anyway.
