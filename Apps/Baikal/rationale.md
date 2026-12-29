# Baikal — rationale

## `auth-default`: what Baikal serves without its admin login

The tile opens `/admin/`, Baikal's web admin. That interface needs a login. The
password is the one the owner chooses in Baikal's install wizard on the first visit. This
is first-visit onboarding of a single admin account. After the wizard finishes,
`/admin/install/` answers only "Installation was already completed", and nothing else can
claim the admin account. The tips and the description tell the owner to open the app
right after installing.

Upstream leaves these paths outside the admin login:

- `/` is a static page ("Baïkal is running alright", plus a link to the admin). It shows no
  user, calendar or contact data.
- `/dav.php`, `/.well-known/caldav` and `/.well-known/carddav` are the CalDAV/CardDAV
  endpoint and its discovery redirects. sabre/dav itself guards them with HTTP Digest (or
  Basic) authentication against the users created in the admin. An unauthenticated
  `PROPFIND` gets `401`.

There is no AppShield gate for this reason. Calendar and contact clients (iOS, DAVx⁵,
Thunderbird) cannot follow a browser SSO login, so a gate in front of `/dav.php` would lock
out every client, and serving those clients is the purpose of the app.
