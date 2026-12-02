# Immich Rationale

## Authentication

Immich keeps its own login. On a box with single sign-on, it also signs people in through the box's
identity provider (native OIDC, with no gate in front). The two work side by side:

- **Immich's own accounts.** The first account is still created on Immich's own sign-up page, and it is
  the admin. Password login stays on.
- **Box SSO.** The `x-compose-app.oidc` block asks Maison to register an OIDC client for this app. On
  every up, Maison writes `OIDC_ISSUER_URL`, `OIDC_CLIENT_ID` and `OIDC_CLIENT_SECRET` into the app's
  `.env`. The login page then shows **Sign in with your server account**. With `autoRegister: true`,
  someone who signs in that way for the first time gets an Immich account. Immich looks users up by
  `sub` first, then links an existing account by e-mail, so the `email` scope is required. Immich makes
  a user admin only when the `immich_role` claim is `admin`. The box's provider sends no such claim, so
  SSO users join as **regular users**, and the admin promotes them under Administration → Users.

The redirect URIs are `/auth/login` and `/user-settings` for the web, and `/api/oauth/mobile-redirect`
for the mobile app. `mobileOverrideEnabled` sends the mobile app back through that https page on the
app's own address instead of its `app.immich://` scheme, so every redirect the box registers is an
https URI on this app. Back-channel logout (`/api/oauth/backchannel-logout`, Immich v3.0.0 and later)
is declared so that signing out of the box can end the Immich session too.

### Storage label claim (`storageLabelClaim: immich_storage_label`)

Immich's default `storageLabelClaim` is `preferred_username`, and the label must be unique. The box's
owner signs in to the provider as `admin`, and Immich gives its first admin the storage label `admin`.
So with the default, the owner's first SSO sign-in under an e-mail that differs from the Immich admin's
tried to create a user labelled `admin` and failed on `user_storageLabel_uq` ("Failed to finish oauth",
seen on holyhorse). The template names a claim the provider never sends, so SSO users get no storage
label: their files go under their user id, as for any user an admin creates. Because the setting is not
the default, Immich also never syncs a label onto an existing user from this claim.

### One person, several logins

The provider gives each of its logins (the box's own login, Yundera Login) a different `sub` for the
same person. Immich links an account to one `sub` only: once an account is linked, signing in with the
same e-mail through the other login is refused ("OAuth authentication failed"). The fix is to unlink the
account (Account Settings → OAuth → Unlink) and sign in through the login wanted.

### Why a config file (`IMMICH_CONFIG_FILE`)

Immich has no environment variables for OAuth. It reads OAuth only from its system config. That is
either the database, which an admin edits in Administration → Settings, or a file named by
`IMMICH_CONFIG_FILE`, in JSON or YAML. Maison can render a file before the app runs. Writing to the
database would need a `started` step that calls the admin API, and there is no admin until someone
signs up.

The file is partial: it sets only `oauth`, and Immich merges it over its defaults. The cost is that
**while a config file is in use, Immich shows the whole settings page read-only** and stops reading the
settings stored in the database. On an existing install, any setting an admin changed in the UI, not
just OAuth, stops being applied once this version is installed, and goes back to Immich's default. An
admin who needs one of those settings back adds it to the file. We accepted this tradeoff: every box
gets working SSO with no configuration, and the settings most installs touch (OAuth) are the ones the
file now owns.

The file is declared under `files` with `ensure: always`, rather than shipped in the seed tree, whose
files are written once. The client secret can rotate and the issuer can move, so each up must
re-render it. The file is `0600` because it holds the client secret, and it is owned by `$PUID`, the
user the server runs as. It is mounted read-only into the `immich` service.

### No SSO: `oauth.enabled: false`

The file is always written, because Immich will not load its config if `IMMICH_CONFIG_FILE` names a
missing file. When the box has no SSO, or runs a Maison build that predates `oidc`, `OIDC_CLIENT_ID` is
empty or unset, and the file must say `enabled: false`.

Maison's template renderer supports `${VAR:-default}` but no conditionals. So the `oauth-enabled` setup
step computes `IMMICH_OAUTH_ENABLED`, which is `true` only when `OIDC_CLIENT_ID` is set, and hands it to
the template through `$MAISON_OUTPUT`. The step writes no file and cannot fail. That matters, because a
failing setup step keeps the app from starting. Every `OIDC_*` reference in the template has an empty
default, so a box without SSO renders an empty issuer, client id and secret. Immich accepts an empty
issuer while OAuth is disabled.

The template does not JSON-escape the values Maison writes. A client id or secret containing `"` or `\`
would produce invalid JSON, and Immich would not start. The box's provider issues URL-safe values, so
this does not happen today.

### Installs outside Maison

On CasaOS, nothing renders `immich.json`. Docker creates an empty `config/` folder, and Immich fails at
startup because the file it is told to read is missing. To run this compose without Maison, create
`/DATA/AppData/immich/config/immich.json` holding `{}`, or remove `IMMICH_CONFIG_FILE`.

## Timezone (`TZ: Etc/UTC` instead of `$TZ`)

The `TZ` environment variable is hardcoded to `Etc/UTC` for the `immich`, `immich-machine-learning`, and `redis` services rather than using the `$TZ` system variable.

Starting with Immich v3.0.0, the server schedules background jobs with a stricter cron library (`cron@4.4.0`) that **rejects an empty or malformed timezone**, crash-looping the API worker with `CronError: ERROR: You specified an invalid date.` The value substituted into `$TZ` by the platform cannot be relied upon to be a valid IANA timezone name (observed values include `/UTC` and `TZ=UTC`), so passing it through would break the app on affected servers.

Immich already operates entirely in UTC — the `database` service hardcodes `TZ: UTC`, and photo timestamps are stored with their original offsets — so pinning `Etc/UTC` matches existing behavior and eliminates the crash risk. `Etc/UTC` is also Immich's own recommended default (see the upstream `example.env`). This does not affect how photo/video capture times are displayed; those come from each file's own metadata.

## Database healthcheck (inline `$$(...)` instead of a named `$$Chksum` variable)

The `database` healthcheck uses inline command substitution — `[ "$$(psql … SUM(checksum_failures) …)" = '0' ]` — rather than assigning the result to a `Chksum` shell variable and testing `$$Chksum`.

Immich's upstream healthcheck stores the count in a `$$Chksum` variable. On Yundera, CasaOS re-serializes the compose file when it imports the app and collapses `$$Chksum` down to `$Chksum`. Docker Compose then treats `$Chksum` as an (unset) interpolation variable and substitutes an empty string, so the test becomes `[ "" = '0' ]`, which always fails — the Postgres container is reported **unhealthy** even though the database is fine (and CasaOS surfaces the whole app as unhealthy). Command substitution `$$(...)` contains no bare `$VAR`, so it survives the collapse and the check evaluates correctly. Functionally identical to upstream: healthy when `checksum_failures = 0`, unhealthy otherwise.

## Database password (`$IMMICH_DB_PASSWORD` + a re-assert after every start)

The Postgres credential is `$IMMICH_DB_PASSWORD`, this app's own secret, generated once by Maison into
its `.env` rather than a literal baked into the compose file. It is seeded from the box-wide password the
app used before, so an install that predates it keeps the value its cluster already has. `POSTGRES_USER` / `DB_USERNAME` stay `postgres`: the role name
is not a secret, and renaming it would not match the role that already owns an existing cluster.

Postgres reads `POSTGRES_PASSWORD` only during `initdb`. An install whose `/DATA/AppData/immich/pgdata`
was created by an earlier revision of this app therefore keeps the password it was initialised with,
while the `immich` service now presents `$IMMICH_DB_PASSWORD` — the server would fail to authenticate
after the update. The `reassert-db-password` step (`at: started`, `run: always`) closes that gap by re-asserting the role password over the Postgres
unix socket, which the image's `pg_hba.conf` grants as `local all all trust`, so no knowledge of the old
password is required. It is idempotent, a no-op on a fresh install where `initdb` already set the same
value, and a failing `started` step is logged and swallowed, so a slow or missing database cannot block the app.
