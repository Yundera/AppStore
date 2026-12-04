# Kiwix Server — rationale

## The PWA manifest and the favicon are served outside the gate, by the app's own router

kiwix-serve has no login of its own, so the whole app sits behind the AppShield SSO gate
(`kiwixserver`), and the backend (`kiwixserver-backend`) is on the app-private network only.
Two static paths are the exception:

- kiwix-serve's pages link `<link rel="manifest" href="./skin/favicon/site.webmanifest?…">`
  with no `crossorigin` attribute, so browsers fetch it **without credentials** and the SSO
  cookie never reaches the gate. The gate answered with a redirect to the login host, and the
  browser logged a CORS error on every page load.
- The manifest is kiwix-serve's built-in, static PWA metadata (empty name, theme colour, two
  icon paths), identical for every visitor. It carries nothing about the user or the content.
- The gate carries **no** `ALLOWED_PATHS` (AppShield matches an exempt path as a raw prefix
  and forwards it un-normalised). Instead `kiwixserver-router` (nginx, in front of the gate,
  as in `Apps/ConvertX`) has one exact-match `location = /skin/favicon/site.webmanifest`, GET
  only, proxied to the backend with that fixed URI. nginx resolves dot segments and
  percent-escapes before matching, so a path such as `/skin/favicon/site.webmanifest/../../content/x`
  normalises to `/content/x` and goes to the gate like every other path. It is not a
  machine-client path, so `OAUTH_RESOURCE` does not apply.
- `/favicon.ico`: the reader page (`/viewer`) declares no icon link, so browsers request the
  default `/favicon.ico`, which kiwix-serve redirects to `/content/favicon.ico` (a 404 and a
  console error). The router answers that one exact path, GET only, with kiwix-serve's own
  built-in icon (`/skin/favicon/favicon.ico`, the one its other pages link), a fixed URI.
  It is the same static image for every visitor and reveals nothing about the content.

## A sample ZIM is downloaded on first start

A ZIM-less kiwix-serve has nothing to show, so on first start, when `/DATA/Media/Kiwix` holds
no `.zim` file, the backend downloads a small sample from Kiwix
(`https://download.kiwix.org/zim/devdocs_en_bash.zim`, the Bash reference manual from DevDocs,
about 0.5 MB; Kiwix's own permanent link to the newest release) and keeps it only if it opens as a ZIM. The download
runs after the server has started, never blocks it, and is attempted until it succeeds once
(marker `AppData/kiwixserver/library/.sample-done`); a user who deletes the sample does not
get it back. This is described in the store description and in the tips.
