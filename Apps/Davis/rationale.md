# Davis — rationale

## `auth-default`: the two endpoints Davis serves without its dashboard login

The web UI the tile opens is `/dashboard`, behind Davis's own mandatory login
(`ADMIN_LOGIN` / `ADMIN_PASSWORD`, generated per install and shown in Maison's
Credentials dialog). Upstream's access control leaves only these paths open:

- `/` — a static status page: the Davis logo and whether CalDAV, CardDAV and WebDAV
  are enabled. It shows no user, calendar or contact data.
- `/dav/` and `/.well-known/caldav`, `/.well-known/carddav` — the DAV protocol endpoint
  and its discovery redirects. Calendar and contact clients cannot follow a web login,
  so these are not behind AppShield or the dashboard login; sabre/dav itself requires
  HTTP Basic authentication against the users created in the dashboard (an
  unauthenticated `PROPFIND` gets `401`).
- `/login`, `/logout` and `/api/v1/health` (no data).

This is why the app has no AppShield gate: a gate in front of `/dav/` would lock out
every CalDAV/CardDAV client, which is the whole purpose of the app.
