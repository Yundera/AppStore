# LazyLibrarian — Rationale

## `ALLOWED_PATHS: "images/manifest.json"` on the AppShield gate

LazyLibrarian's pages link a web app manifest (`<link rel="manifest" href="images/manifest.json">`).
Browsers fetch a manifest without credentials, so the SSO cookie never reaches the gate: it
answered with a 302 to the login host, which the browser then blocked as a cross-origin
redirect, logging a console error on every page load.

`/images/manifest.json` is a static file shipped in the image: the app name, a one-line
description, theme colours and the file names of its icons. It carries nothing about the user,
their authors, books or settings, so it is exempted from the gate. The match is per path
segment: `/home`, `/authors`, `/config`, `/api` and every other route, including the rest of
`/images/`, stay behind the SSO login. It is not a machine-client path, so `OAUTH_RESOURCE`
(Bearer tokens) does not apply; the other remedy, `crossorigin="use-credentials"` on the
link, is in LazyLibrarian's templates and not something the listing can change.
