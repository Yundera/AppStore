# Immich Rationale

## Authentication

Immich keeps its own login. On a box with single sign-on, it also signs people in through the box's
identity provider (native OIDC, with no gate in front). The two work side by side:

- **Immich's own accounts.** Under Maison, the `first-admin` step creates the admin on a fresh install
  (below); elsewhere the first account is created on Immich's own sign-up page. Password login stays on.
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
seen on holyhorse). The `sso-config` step names a claim the provider never sends, so SSO users get no storage
label: their files go under their user id, as for any user an admin creates. Because the setting is not
the default, Immich also never syncs a label onto an existing user from this claim.

### One person, several logins

The provider gives each of its logins (the box's own login, Yundera Login) a different `sub` for the
same person. Immich links an account to one `sub` only: once an account is linked, signing in with the
same e-mail through the other login is refused ("OAuth authentication failed"). The fix is to unlink the
account (Account Settings → OAuth → Unlink) and sign in through the login wanted.

### SSO settings merged into Immich's stored settings (`sso-config` step)

Immich has no environment variables for OAuth. It reads OAuth from its system config, which lives
either in the database (the `system-config` row of `system_metadata`, what Administration → Settings
edits) or in a file named by `IMMICH_CONFIG_FILE`.

**Not a config file.** An earlier revision of this listing rendered OAuth into `IMMICH_CONFIG_FILE`.
While a config file is in use, Immich ignores the stored settings entirely and locks the settings page.
Every setting an admin had changed fell back to Immich's default on update. On a real box this turned
120 trash days into 30, which would have made the next nightly cleanup permanently delete every item
trashed between 30 and 120 days earlier. Existing installs carry settings like these, so the listing
must not take the settings over.

**The step.** `sso-config` (`at: started`, `run: always`) waits for the database, and on a fresh install
for Immich's migrations to create `system_metadata`, then merges into the stored row:

- written on every up, because the box owns them: `enabled`, `issuerUrl`, `clientId`, `clientSecret`
  (a rotated secret lands on the next up), `storageLabelClaim` (below), `mobileOverrideEnabled` and
  `mobileRedirectUri` (`$APP_URL/api/oauth/mobile-redirect`);
- written only when absent: `buttonText`;
- left alone: every other OAuth key (`autoRegister`, `scope`, … at Immich's defaults) and every
  non-OAuth setting.

Values reach psql as variables interpolated with `:'name'`, which quotes them as SQL literals, so
nothing the provider issues can break the statement. Immich caches its config, so the step restarts
the `immich` service only when the row actually changed: once at first enable, then on a secret
rotation or an issuer change. A failing `started` step is logged and retried on the next up, so a slow
database never blocks the app.

**No SSO.** When `OIDC_CLIENT_ID` is empty (the box has no SSO, the owner turned SSO off for this app,
or Maison predates `oidc`), the step turns OAuth off, but only if the stored OAuth is still the box's
client: `.sso-client-id` in the app folder records the client id the step last wrote, and OAuth is
disabled only when the stored `clientId` matches it. An admin who configured their own provider on a
box without SSO keeps it. On a box with SSO, the box's client does replace a provider an admin had set up
by hand; turn SSO off for the app to keep one's own.

**Leftover of the config-file revision.** The step deletes `config/immich.json` (it held the client
secret) and the empty `config/` folder. The settings stored in the database were never touched while the
file was in use, so on update they apply again as they were.

**Outside Maison** (CasaOS), nothing sets `OIDC_*` and the step does not run: Immich keeps its own login.

### The admin account is created at install (`first-admin` step)

A fresh Immich sends everyone to its admin sign-up page until an admin exists. That page replaces the
login page, so the **Sign in with your server account** button cannot be reached, and a fresh install
showed Immich's onboarding instead of the server sign-in (seen on demo1).

**Fresh install.** `first-admin` (`at: started`, `run: always`) waits for the database and for Immich's
`user` table, and when Immich has **no user at all** it:

1. calls Immich's own one-time `POST /api/auth/admin-sign-up` from inside the `immich` container
   (`node`'s `fetch`, after `/api/server/ping` answers), for `$APP_EMAIL` (the box owner's e-mail, the
   same one the box's login gives the owner), named after its local part, with the app's own
   `IMMICH_ADMIN_PASSWORD` secret (`password:24` under `x-compose-app.secrets`, generated by Maison
   before any step runs and handed to the container with `-e`; the step generates nothing itself);
2. marks onboarding done: the server's `admin-onboarding` and the admin's own `onboarding` user
   metadata, so the owner lands in the photo library, not in Immich's welcome wizard;
3. records through `$MAISON_ENV` (added to `.env` only when missing) `IMMICH_ADMIN_EMAIL` and
   `IMMICH_ADMIN_SIGNUP_PASSWORD`, the secret's value, which says "this secret is the admin's password".

The owner's first sign-in through the box links to this admin by e-mail (no `sub` yet), so with SSO
the owner is admin without ever typing a password. The password is the way in without SSO, and
for the mobile app.

**Existing install.** With any user present, the step creates nothing. It records the oldest live
admin's e-mail as `IMMICH_ADMIN_EMAIL`, and no password, since the admin chose their own. The
`IMMICH_ADMIN_PASSWORD` secret is generated there too (Maison generates every declared secret), but it
is not that admin's password, which is why the credentials entry does not show the secret directly.

**Run once in effect.** The step exits at once when `IMMICH_ADMIN_EMAIL` is set. Before the sign-up it
checks that the user count is zero, and Immich's endpoint itself refuses a second admin, so a retry
after a failure (a `started` step is retried on the next up) cannot create two.

**Credentials.** `username: ${IMMICH_ADMIN_EMAIL:-}` / `password: ${IMMICH_ADMIN_SIGNUP_PASSWORD:-}`:
a fresh install shows both, an existing one shows the admin's e-mail alone (the note says the password
is the one chosen at sign-up). `prompt: false`: on a box with SSO the tile opens Immich directly and
the password stays under the tile menu's **Credentials**; on a box without SSO Maison prompts it on
first click, as the only way in. There is no `change` entry: Immich keeps its own password, which
the admin changes in Immich's Account Settings, so Maison cannot show a changed one.

**Outside Maison** steps do not run, so the admin is created on Immich's sign-up page as before.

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

On a fresh install the Postgres image runs `initdb` against a temporary server that listens on the unix
socket only, then stops it and starts the real server. A readiness probe over the socket could succeed
against that temporary server, and the `ALTER` then hit the gap while the real one started ("connection
to server on socket … failed"), so the step failed on a fresh install. It now asks for readiness over TCP
(`pg_isready -h 127.0.0.1`, which only the real server answers) and retries the `ALTER` itself until it
succeeds, running the last try unguarded so a real failure still reports its own error.

## Postgres stays on 14 with Immich v4

Upstream recommends Postgres 19 with v4 but does not require it: v4 needs VectorChord 0.4 or later, and
the pinned image has 0.4.3. Moving to 19 converts the database files in place and keeps a full copy of the
old ones (`14.bak`), so it is a change of its own, with its own backup and free-space questions. Upstream
plans to deprecate versions below 18 in v5, so it has to be done before then.

## `/cache` in the server (`cache/`)

Upstream asks for this mount since v4, for files Immich can download again (reverse-geocoding data first).
v4.0.1 does not write there yet. The server runs as `$PUID:$PGID`, so the folder is declared under
`folders` to be writable from the first use, and it is left out of backups like `model-cache/`.

## Search model on fresh installs

v4 gives a fresh install a newer smart-search model (`ViT-B-16-SigLIP2__webli`) and keeps the model an
existing install already uses, so an update re-indexes nothing. The new model fits the 2G limit: raising
it to 3G did not make indexing faster (about 3.5 s a photo at `cpus: '0.5'`, on holyhorse, 2026-12-28).
