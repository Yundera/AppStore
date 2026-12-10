# Booksonic-Air — rationale

## Login

Booksonic-Air creates a built-in `admin` account on its first start, with the default
password the upstream image documents and its own login page displays. The image
has no documented setting (environment variable, config key or CLI) to choose that password up
front. The listing therefore puts the AppShield gate (`booksonicair`) in front of everything:
platform SSO where the box has it, the generated `APPSHIELD_PASSWORD` otherwise. Booksonic is
on the app's own network only and publishes no port, so its own login is reachable only by
someone the gate has already let in. The tips tell that user to change the built-in password
under **Settings > Users**. No password is set by the listing.

The Subsonic API (`/rest/`) is behind the same gate, so the Booksonic Android app and other
Subsonic players cannot sign in. This is stated in the tips. No path is opened with
`ALLOWED_PATHS`.

## `/icons/site.webmanifest` is served outside the gate, by the app's own router

- Every Booksonic page links `<link rel="manifest" href="/icons/site.webmanifest">` with no
  `crossorigin` attribute, so browsers fetch it without credentials and the SSO cookie never
  reaches the gate. The gate would answer with a redirect to the login host, and the browser
  would log a CORS error on every page.
- The manifest is a static file from the image (app name, theme colour, icon paths). It is
  the same for every visitor, Booksonic serves it without a login itself, and it says nothing
  about the user.
- The gate has **no** `ALLOWED_PATHS`, because AppShield matches an exempt path as a raw
  prefix. Instead `booksonicair-router` (nginx, in front of the gate, as in
  `Apps/AirsonicAdvanced`) has one exact-match `location = /icons/site.webmanifest`. It accepts
  only GET and proxies to Booksonic with that fixed URI. nginx resolves dot segments and
  percent-escapes before matching, so a path such as `/icons/site.webmanifest/../../index` goes
  to the gate like every other path.

## Container user and the media folders

`booksonicair-app` is LinuxServer's image. Its init runs as root, then the server runs as the
`abc` user remapped to `PUID`/`PGID` (rule D4). It mounts the box's shared
`/DATA/Media/Audiobooks` (its library) and `/DATA/Media/Podcasts` (downloaded episodes)
read-write, which is disclosed in the description. Its settings and database (`/config`),
playlists and other media are under `/DATA/AppData/booksonicair/`. No privilege, capability or
host namespace is added.

## The image is no longer updated

LinuxServer marks `linuxserver/booksonic-air` deprecated; `v2201.1.0-ls53` (December 2024) is
its last build, for amd64 and arm64. Booksonic-Air upstream has had no release since 2201.1.0.
The description says so. The gate in front means only signed-in users of the box reach it.
