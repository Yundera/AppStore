# Glance — rationale

## `/manifest.json` is served outside the gate, by the app's own router

Glance's page links its PWA manifest (`<link rel="manifest" href="/manifest.json?v=…">`)
without `crossorigin="use-credentials"`, so browsers fetch it without cookies and the SSO
cookie never reaches the gate. The gate answers with a 302 to the login host, which the
browser blocks as a cross-origin redirect, logging a console error on first load (observed on
demostaging2). `/manifest.json` is PWA metadata (app name, theme colours, icon paths) and
carries nothing about the user or the dashboard's content.

The gate carries **no** `ALLOWED_PATHS`: AppShield matches an exempt path as a raw prefix and
forwards it un-normalised. Instead `glance-router` (nginx, in front of the gate, as in
`Apps/ITTools` and `Apps/Anse`) has one exact-match `location = /manifest.json`, proxied to
the backend with that fixed URI. nginx resolves dot segments and percent-escapes before
matching, so a path such as `/manifest.json/../api/pages/home/content/` normalises to
`/api/pages/home/content/` and goes to the gate like every other path, `/`, the API and the
gate's own `/AppShield/` endpoints included. This is not a machine-client path, so
`OAUTH_RESOURCE` does not apply; the other remedy, `crossorigin="use-credentials"` on the
link, is in Glance's built HTML and not something the listing can change.

## No Docker socket

The upstream listing mounts `/var/run/docker.sock` for Glance's Docker containers widget.
This listing does not: the socket is root-equivalent access to the host, and the widget is
optional. The description says so.
