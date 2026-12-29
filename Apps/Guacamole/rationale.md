# Guacamole — Rationale

## What exception is requested

`auth-default`: the first administrator's generated password is written into the app's
database, instead of through an environment variable, a config key or a CLI.

- `seed/init/002-create-admin-user.sh` inserts `guacadmin` into `guacamole_entity` and
  `guacamole_user`, with a random 32-byte salt and the SHA-256 hash of the per-app secret
  `GUACAMOLE_ADMIN_PASSWORD`. PostgreSQL's entrypoint runs it once, on an empty data directory.
- `credentials.change` in the compose updates the same hash and salt when the owner changes
  the password in Maison.

The login itself is on by default and mandatory. There is no anonymous access and no sign-up.

## Why it is necessary

Guacamole 1.6.0 has no environment variable, config key or CLI that sets the administrator's
password. Upstream creates that account with SQL too: its `002-create-admin-user.sql` inserts
`guacadmin` with the public password `guacadmin`, to be changed by hand after the first login.
Shipping that would put a known administrator login on the internet at every install.

Writing the row is documented upstream. The manual describes `password_hash` and
`password_salt`, and gives this same `INSERT` as the way to create a user or change a password
outside the web UI:
<https://guacamole.apache.org/doc/1.6.0/gug/jdbc-auth-schema.html>

## Mitigations

- The script is upstream's with only the hash and salt replaced; the permission grants are
  unchanged. The hash is the one Guacamole computes itself:
  `SHA-256(password || UPPERCASE_HEX(salt))`.
- It fails closed: with an empty password, or any SQL error, database initialisation aborts
  and no account is created.
- An upgrade does not rerun it. The Guacamole image is pinned, and this script ships beside
  the schema it writes to (`001-create-schema.sql`), so a version bump has to review both.
- PostgreSQL is on the app's internal network only and publishes no port.

## Alternatives considered

- **Upstream's SQL, then change the password through the web app.** The public default login
  exists until the change succeeds. Hiding that window needs a second, private copy of the web
  app run from a step that blocks startup.
- **AppShield, or Guacamole's own SSO extensions.** Neither yields an administrator: accounts
  Guacamole creates for externally authenticated users get READ on themselves and nothing else,
  so the grant would still be SQL. A gate would also lock out people the owner gives a
  Guacamole account or a sharing link but who have no login on the server.
- **`user-mapping.xml`.** It takes a password from a file, but has no administrator and no web
  administration of connections.

## Data protection

Only the salted hash is stored in the database. The script never touches an existing database,
so users, connections and a changed password survive updates and reinstalls from a backup.
