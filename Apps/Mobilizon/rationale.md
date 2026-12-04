# Mobilizon — Rationale

## What exception is requested

- **Deliberately public pages** (`auth-default`, `auth-gate`): Mobilizon's home page, search,
  "about this instance" page, and the events and groups an owner publishes as *public* are
  readable without signing in, and are served to other fediverse servers over ActivityPub.
- **The instance host follows `APP_HOST`** (`own-address`) although Mobilizon writes it into its
  data.
- **PostGIS image from `imresamu/postgis`**, not `postgis/postgis`.

## Why it is necessary

**Public pages:** Mobilizon is an events platform: a public event exists to be found and opened
by people who have no account, from a shared link, a search engine or another Mobilizon or
Mastodon server. There is no setting that puts the read side behind the login; a gate in front
(AppShield) would break exactly that, plus federation (remote servers fetch actors and events
and POST to the inboxes without a browser session).

**Instance host:** `MOBILIZON_INSTANCE_HOST` is both the address Mobilizon builds every link at
and the only origin its GraphQL websocket (`/graphql_socket`, Phoenix `check_origin`) accepts.
It has to be the address the tile opens, which is `APP_HOST`. Spelling it on the dot form as a
"permanent identity" (the Synapse / Vaultwarden exception) would make a box whose primary form
is the dash one open the app on an origin its websocket refuses. Mobilizon also writes the host
into the URL of every profile, group and event it creates, and upstream does not support
changing it afterwards, so the tips tell the owner to keep the app on the address it was first
opened at.

**PostGIS:** Mobilizon requires PostgreSQL with PostGIS. The `postgis/postgis` images are
amd64 only (its README: "Supported architecture: amd64"; every 17-3.x tag on Docker Hub lists
only amd64). `imresamu/postgis` is the multi-arch (amd64 + arm64) build of the same
docker-postgis recipe, published by one of its maintainers, on the official `postgres` base, with
the same environment, data directory and init scripts. `17-3.6.1-alpine3.23` is a manifest list
with amd64 and arm64.

## Mitigations

- **Nothing can be written without an account.** Registrations are closed
  (`MOBILIZON_INSTANCE_REGISTRATIONS_OPEN=false`). The only account is the administrator, created
  at install with Mobilizon's documented CLI (`mobilizon_ctl users.new --admin --password`) and a
  generated password (`MOBILIZON_ADMIN_PASSWORD`, shown under Credentials, changeable from Maison
  through `mobilizon_ctl users.modify`). There is no default account and no first-visit
  onboarding, so the window before the step runs has no login anyone could claim.
- **Mobilizon's anonymous features stay at their safe upstream defaults:** anonymous event
  creation and anonymous reports are off; anonymous participation is off on every event unless its
  organizer turns it on, and then needs email confirmation.
- **Only published content is public.** Drafts, unlisted and private events, group discussions,
  resources and member lists, the settings and the admin area all require the login.
- The database is on the app's internal network only; the web service runs as `nobody`; no
  published port, no extra capabilities, no Docker socket. Memory limits 1G (app) and 512M
  (database).

## Alternatives considered

- **AppShield in front:** hides public events from the people they are published for and blocks
  federation; Mobilizon's own login already guards every write.
- **First-visit onboarding:** Mobilizon has none; the CLI is how it documents creating an
  administrator.
- **Turning federation off** (`MOBILIZON_INSTANCE_FEDERATING=false`): possible, but federation
  is a core feature; remote content only arrives for what the owner follows, and comments on an
  event can be moderated or disabled per event.
- **`postgis/postgis`:** drops arm64 boxes. **Building our own PostGIS image:** not allowed in the
  store.

## Data protection

All state lives under `/DATA/AppData/mobilizon/`: `db/` (PostgreSQL: accounts, profiles and their
keys, events, groups, settings) and `uploads/` (pictures and participant exports). It survives
uninstall and reinstall. The admin step never touches existing data: it does nothing once any
administrator exists in the database, so a restored backup keeps its own accounts and passwords.
