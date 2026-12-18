# BentoPDF — rationale

## No data volume

`bentopdf-backend` (`ghcr.io/alam00000/bentopdf`) is a static site served by an unprivileged
nginx (uid 101). Every PDF tool runs in the browser (pdf-lib, PDF.js and WebAssembly builds of
qpdf, Tesseract and LibreOffice). Documents are never uploaded and the server writes nothing:
results are downloaded straight from the browser, and preferences are kept in the browser's
`localStorage`. There is therefore no state location to map. The only folder under
`/DATA/AppData/bentopdf/` is the AppShield gate's own `gate/` (its sessions).

## Container users

`bentopdf-backend` runs as the image's user (uid 101) and has no bind mount at all.
`bentopdf-router` is the stock nginx image (root master process) and has no bind mount either
(rule D1). No privilege, capability or host namespace is added.

## `/site.webmanifest` is served outside the gate, by the app's own router

Browsers fetch a page's `<link rel="manifest">` without credentials, so the SSO cookie never
reaches the gate: it answers with a 302 to the login host, which the browser then blocks as a
cross-origin redirect, logging a console error on every first load. `/site.webmanifest` is
static PWA metadata (app name, theme colours, icon paths) and carries nothing about the user.

The gate carries **no** `ALLOWED_PATHS`: AppShield matches an exempt path as a raw prefix and
forwards it un-normalised. Instead `bentopdf-router` (nginx, in front of the gate, as in
`Apps/ITTools` and `Apps/Vaultwarden`) has one exact-match `location = /site.webmanifest`,
proxied to the backend with that fixed URI. nginx resolves dot segments and percent-escapes
before matching, so `/site.webmanifest/../merge-pdf` normalises to `/merge-pdf` and goes
through the gate like every other path, the gate's own `/AppShield/` endpoints included. This
is not a machine-client path, so `OAUTH_RESOURCE` does not apply; the other remedy,
`crossorigin="use-credentials"` on the link, is in BentoPDF's built HTML and not something the
listing can change.
