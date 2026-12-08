# RetroArch — rationale

## No data volume

`retroarch-backend` (`inglebard/retroarch-web`) serves the RetroArch Web Player: RetroArch
compiled with Emscripten, delivered as static files by nginx. The emulator and its cores run
in the browser. Games a user adds, save files, save states and RetroArch's settings are
written to the browser's own storage (IndexedDB) on the user's device, never to the
container, and the server receives none of them. There is therefore no state location to
map, and only the gate's folder exists under `/DATA/AppData/retroarch/`.

At start the image's entrypoint regenerates two file indexes (`.index-xhr`) inside its own
web root from the files baked into the image. They are derived data, rebuilt on every start,
and not state.

## Container user

`retroarch-backend` runs as the image's default user (root, then nginx's own worker user) and
touches no host path at all: it has no bind mount (permissions rule D1). No privilege,
capability or host namespace is added.

## Image pin

Upstream publishes only the `latest` tag, so the image is pinned by the digest of its
multi-architecture index (amd64, arm64, arm/v7), which carries RetroArch 1.22.2
(`RETROARCH_VERSION` in the image).

## Login

The web player has no login of its own, so the AppShield gate (`retroarch`) is the route's
service and the only way in: platform SSO where the box has it, the generated
`APPSHIELD_PASSWORD` otherwise. The backend is on the app's own network only and publishes
no port.
