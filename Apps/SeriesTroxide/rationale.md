# Series Troxide — rationale

## AppShield is the login; the image's own basic auth is off

`seriestroxide-backend` is LinuxServer's KasmVNC desktop image. Its only login is an optional
HTTP basic auth (`CUSTOM_USER` / `PASSWORD`), off when `PASSWORD` is unset. The listing leaves it
unset on purpose and puts the AppShield gate (`seriestroxide`) in front as the only routed
service: platform SSO where the box has it, the generated `APPSHIELD_PASSWORD` otherwise. The
backend is on the app's own network only and publishes no port, so it is reached only through
the gate. Setting the basic auth as well would make the user sign in twice.

## `seriestroxide-router` answers one dead script reference

The image's KasmVNC web client page (LinuxServer's kclient) still has
`<script src="public/js/pcm-player.js">`, but kclient moved that audio player into `kclient.js`
in August 2024 and no longer ships the file. Every page load would log a first-party 404 and a
refused-script console error, and the deprecated image will not be rebuilt to fix it. The
listing therefore puts a pinned nginx router behind the gate, on the app's own network only (as
in `Apps/qBittorrent`): the gate's `BACKEND_HOST` is the router, which answers exactly
`/public/js/pcm-player.js` with an empty script and proxies every other request, websockets
included, to the desktop unchanged. Nothing is opened past the gate.

## Root init (D1)

`seriestroxide-backend` has no `user:`: LinuxServer's s6 init runs as root, owns `/config` for
`$PUID:$PGID` and runs the desktop and Series Troxide as that user. It touches only its own app
folder (`/DATA/AppData/seriestroxide/config`). The router (stock nginx) mounts nothing. No privilege, capability or host namespace is added,
and `/dev/dri` is not mapped (a GPU only speeds up encoding).

## The image is no longer updated

LinuxServer.io marks `linuxserver/series-troxide` deprecated ("Cannot compile upstream and lack
of development"). `v0.5.1-ls63` (2025-02-03) is its last build, for amd64 and arm64, and is the
same digest as `latest`. Series Troxide v0.5.1 is upstream's latest release. The description
says so. The gate in front means only signed-in users of the box reach the desktop.
