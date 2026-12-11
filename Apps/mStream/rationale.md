# mStream — rationale

## Login

mStream has no login until an administrator creates a user in its admin panel: with no
users it runs in "public mode", where every visitor has full access, including the admin
API. The image has no documented setting (environment variable or config key taking a
plain password) to create the first user up front; users live in mStream's database. The
listing therefore puts the AppShield gate (`mstream`) in front of everything: platform SSO
where the box has it, the generated `APPSHIELD_PASSWORD` otherwise. mStream is on the app's
own network only and publishes no port, so it is reachable only by someone the gate has
already let in. No password is written in the listing.

mStream's API is behind the same gate, so the mStream mobile apps cannot sign in. This is
stated in the tips. No path is opened with `ALLOWED_PATHS`.

## `/assets/fav/site.webmanifest` is served outside the gate, by the app's own router

- Every mStream page links `<link rel="manifest" href="assets/fav/site.webmanifest">` with
  no `crossorigin` attribute, so browsers fetch it without credentials and the SSO cookie
  never reaches the gate. The gate would answer with a redirect to the login host, and the
  browser would log a CORS error on every page.
- The manifest is a static file from the image (app name, theme colour, icon paths). It is
  the same for every visitor and says nothing about the user.
- The gate has **no** `ALLOWED_PATHS`, because AppShield matches an exempt path as a raw
  prefix. Instead `mstream-router` (nginx, in front of the gate, as in `Apps/AirsonicAdvanced`)
  has one exact-match `location = /assets/fav/site.webmanifest`. It accepts only GET and
  proxies to mStream with that fixed URI. nginx resolves dot segments and percent-escapes
  before matching, so a path such as `/assets/fav/site.webmanifest/../../api` goes to the
  gate like every other path.

## Container user and the music folder

`mstream-app` is LinuxServer's image. Its init runs as root, then the server runs as the
`abc` user remapped to `PUID`/`PGID` (rule D4). It mounts the box's shared
`/DATA/Media/Music` folder read-write as its library, which is disclosed in the description.
Its settings, database, album art, waveforms and logs (`/config`) are under
`/DATA/AppData/mstream/`. No privilege, capability or host namespace is added.
