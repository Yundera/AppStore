# uMap — Rationale

## What exception is requested

- The whole app sits behind an AppShield gate **and** keeps uMap's own login (two sign-ins).
- One path, `/manifest.webmanifest`, is served outside the gate.
- The database image is `imresamu/postgis`, not the official `postgis/postgis`.
- `umap-router` and `umap-paths` (nginx) and `umap-db` (PostGIS) have no `user:` and start as
  root, as their images do.

## Why it is necessary

**Gate plus uMap login:** uMap's login only guards *writing*. Its home page, search, user pages,
the map viewer (for any map an owner sets to "Everyone" or "Anyone with link"; new maps start as
drafts) and its `/ajax-proxy/` (which fetches any URL server-side) all answer anonymous visitors by
design, and no setting turns that off. So uMap's login alone cannot make a fresh session land on
a login (`auth-gate`). The gate closes everything; uMap's login, with anonymous map creation off
(`UMAP_ALLOW_ANONYMOUS=False`), still decides who can create and edit maps, and owns them.

**Public manifest:** uMap's pages link `<link rel="manifest" href="/manifest.webmanifest">` with
no `crossorigin` attribute, so browsers fetch it without credentials and the SSO cookie never
reaches the gate: the gate answered with a redirect to the login host and the browser logged a
CORS error on every load. The manifest is static PWA metadata (two icon paths under `/static/`,
answered by uMap's `webmanifest` view, GET only), identical for every visitor, and carries nothing
about the user or the maps.

The gate carries **no** `ALLOWED_PATHS` (AppShield matches an exempt path as a raw prefix and
forwards it un-normalised). Instead `umap-router` (nginx, in front of the gate, as in
`Apps/ConvertX` and `Apps/CelestoryVoltask`) has one exact-match `location = /manifest.webmanifest`,
GET only, proxied to uMap with that fixed URI. nginx resolves dot segments and percent-escapes
before matching, so a path such as `/manifest.webmanifest/../admin/` normalises to `/admin/`
and goes to the gate like every other path. This is not a machine-client path, so
`OAUTH_RESOURCE` does not apply.

**PostGIS image:** uMap needs PostGIS. The official `postgis/postgis` tags are published for
amd64 only (checked on Docker Hub and the registry: `17-3.6`, `17-3.6-alpine`, `16-3.6` list
`amd64` only), which would drop arm64 boxes. `imresamu/postgis` is built from the same
`docker-postgis` Dockerfiles by Imre Samu, one of that project's maintainers, as its multi-arch
build; `17-3.6.1-alpine3.23` is a manifest list for `linux/amd64` and `linux/arm64`. It is pinned
by digest as well as tag, because the tag follows PostgreSQL 17 minor releases.

**Root containers:** the nginx master writes its pid and cache paths, which only root can in that
image; the PostGIS entrypoint chowns `PGDATA` and then drops to `postgres`.

## Mitigations

- Only `umap-router` is routed. It and the gate (for back-channel logout) are on the shared
  network; the file server `umap-paths`, uMap and the database are on the app's own network. No
  published port. The router sends everything but the manifest to the gate.
- uMap itself runs as `$PUID:$PGID`. `umap-paths` mounts `static/` and `uploads/` read-only and
  serves straight from disk only static files and `uploads/pictogram/`; layer data goes through
  uMap, which checks map permissions.
- All mounts are inside `/DATA/AppData/umap/`. No user folder, Docker socket, capability or host
  network.
- Memory limits on every service (router 64M, gate 128M, file server 64M, uMap 512M, database
  512M).

## Alternatives considered

- **uMap's login alone:** fails `auth-gate` (anonymous read, open ajax proxy), see above.
- **Gate with anonymous creation on, no uMap account:** maps would belong to no one and be
  editable only through a secret link kept in one browser's cookie.
- **Official `postgis/postgis`:** amd64 only. **Plain `postgres` + installing PostGIS at runtime:**
  needs a custom image or package installs on every start; building our own image is not allowed.

## Data protection

All state lives under `/DATA/AppData/umap/`: the database (`db/`: maps, users, sessions,
settings), the map layers and their versions (`uploads/`) and the gate's sessions (`gate/`).
`static/` is rebuilt on every start and excluded from backups. The `admin-account` step only
creates the administrator when no `admin` user is in the database, so a reinstall over restored
data keeps its own accounts and passwords. uMap has no sign-up page; further accounts are added
by an administrator.

The `osm-tiles` step replaces uMap's only stock background, CARTO's Positron (its tile server now
answers keyless requests with an "API key required" image), with OpenStreetMap's standard tiles
as the default layer, through uMap's own `TileLayer` model. It acts only while there is no
OpenStreetMap layer and the default layer is still the stock Positron (or there is none), so a
restored install keeps its own background layers. No map references a tile layer row: each map
keeps a copy of its background in its own settings.
