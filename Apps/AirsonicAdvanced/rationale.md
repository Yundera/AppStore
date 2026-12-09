# Airsonic-Advanced — rationale

## Login

Airsonic-Advanced creates a built-in `admin` account on its first start. Its login page
states that first sign-in and asks the user to change it. The image has no documented
setting (environment variable, config key or CLI) to choose that password up front. Its
Subsonic API `changePassword` only adds a credential, so the built-in one stays valid either
way. The listing therefore puts the AppShield gate (`airsonicadvanced`) in front of
everything: platform SSO where the box has it, the generated `APPSHIELD_PASSWORD` otherwise.
Airsonic is on the app's own network only and publishes no port, so its own login is
reachable only by someone the gate has already let in. The tips tell that user to replace the
built-in password under **Settings > Credentials**. No password is written in the listing.

The Subsonic API (`/rest/`) is behind the same gate, so Subsonic mobile and desktop players
cannot sign in. This is stated in the tips. No path is opened with `ALLOWED_PATHS`.

## `/icons/site.webmanifest` is served outside the gate, by the app's own router

- Every Airsonic page links `<link rel="manifest" href="/icons/site.webmanifest">` with no
  `crossorigin` attribute, so browsers fetch it without credentials and the SSO cookie never
  reaches the gate. The gate would answer with a redirect to the login host, and the browser
  would log a CORS error on every page.
- The manifest is a static file from the image (app name, theme colour, icon paths). It is
  the same for every visitor, Airsonic serves it without a login itself, and it says nothing
  about the user.
- The gate has **no** `ALLOWED_PATHS`, because AppShield matches an exempt path as a raw
  prefix. Instead `airsonicadvanced-router` (nginx, in front of the gate, as in `Apps/VERT`)
  has one exact-match `location = /icons/site.webmanifest`. It accepts only GET and proxies to
  Airsonic with that fixed URI. nginx resolves dot segments and percent-escapes before
  matching, so a path such as `/icons/site.webmanifest/../../index` goes to the gate like
  every other path.

## Container user and the music folder

`airsonicadvanced-app` is LinuxServer's image. Its init runs as root, then the server runs
as the `abc` user remapped to `PUID`/`PGID` (rule D4). It mounts the box's shared
`/DATA/Media/Music` folder read-write as its music library, which is disclosed in the
description. Its settings and database (`/config`), playlists and podcasts are under
`/DATA/AppData/airsonicadvanced/`. No privilege, capability or host namespace is added.
