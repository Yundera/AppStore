# Snapdrop — Rationale

## `/manifest.json` is served past the AppShield gate, by the app's own router

Snapdrop's page links a web app manifest (`<link rel="manifest" href="manifest.json">`).
Browsers fetch a manifest without credentials, so the SSO cookie never reaches the gate: it
would answer with a 302 to the login host, which the browser then blocks as a cross-origin
redirect, logging a console error on every page load. The other remedy,
`crossorigin="use-credentials"` on the link, is in Snapdrop's `index.html` and not something
the listing can change.

`/manifest.json` is a static file shipped in the image: the app name, theme colours and the
file names of its icons. It carries nothing about the user, their devices or anything they
send. It is exempted by the app's router (`snapdrop-router`, the `Apps/Vaultwarden` layout),
**not** by AppShield's `ALLOWED_PATHS`: that option matches a path prefix, and the image's
nginx resolves `..`, so `ALLOWED_PATHS: manifest.json` let `/manifest.json/../server` reach the
signalling websocket without a login. The router instead uses nginx's exact match,
`location = /manifest.json`, which is applied to the path after nginx has decoded it and
resolved every `.`/`..` segment, and it always asks the backend for the fixed URI
`/manifest.json`, never for what the client sent. Every other request, the page, its scripts
and the signalling websocket (`/server`) included, goes to the gate. It is not a
machine-client path, so `OAUTH_RESOURCE` (Bearer tokens) does not apply.

## The backend's nginx site is replaced, to keep the gate's cookie from other devices

Snapdrop's signalling server takes the whole `Cookie` header as a device's id
(`request.headers.cookie.replace('peerid=', '')`) and sends that id to every other device.
Behind the gate the header also carries the gate's session cookie, which would then be handed
to every device on the app. The listing ships the image's own default site
(`root/defaults/nginx/site-confs/default.conf.sample`, port 80 only) as an inline config
mounted at `/config/nginx/site-confs/default.conf`, with one change: the `/server` location
passes the signalling server only its own `peerid` cookie, or no `Cookie` header on a first
visit.

## Device discovery: every signed-in device sees every other one

Snapdrop's signalling server groups devices by the client address it reads from
`X-Forwarded-For`. The image's own nginx sets that header to its direct peer, which here is
always the gate, so every device that has signed in to this app is shown to every other one.
On a personal server behind single sign-on these are the owner's (or the household's) devices,
which is the point of the app; nobody who has not signed in can reach the websocket at all.

## Image maintenance

LinuxServer.io marked `linuxserver/snapdrop` deprecated (last build `b8b78cc2-ls173`,
February 2025) because upstream Snapdrop is no longer developed; it recommends PairDrop, which
this store also lists. The listing pins that final build and says so in its description.
