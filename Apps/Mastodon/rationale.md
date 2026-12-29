# Mastodon — Rationale

## What exception is requested

1. **A deliberately public surface.** Mastodon is a federated social network server. Profiles,
   public posts, the server's About page and the federation endpoints (ActivityPub inboxes,
   WebFinger, NodeInfo) answer without a login. Everything else needs one: the home
   timeline, posting, settings, direct messages and the admin area all redirect to
   Mastodon's own sign-in. Registrations are closed at install.
2. **The Owner's password is not a `secrets` entry.** The Owner account is created by
   Mastodon's documented CLI, `tootctl accounts create … --role Owner`. tootctl generates the
   password itself and has no option to set one. The `owner-account` step records the
   password it printed in the app's `.env` through `$MAISON_ENV`, and the `credentials`
   entry shows it from there. No `change` is declared, because the password is changed in
   Mastodon itself (Preferences → Account).
3. **The VAPID (web push) keypair comes from a step.** It is an EC keypair in Mastodon's own
   encoding, which no secrets generator produces (the `Apps/Wger` exception). The
   `vapid-keys` step runs the image's documented `generate-vapid` helper once and keeps the
   result in `.env`.

## Why it is necessary

- A Mastodon server that hides profiles and posts behind a gate cannot federate: other
  servers fetch them anonymously, and the mobile apps sign in through Mastodon's own OAuth.
  An SSO gate in front would break both, which is the point of the app.
- Seeding a chosen password would mean writing into Mastodon's database, which the store
  forbids. Taking the password tootctl generated uses only the app's documented CLI.

## Mitigations

- The tile opens `/auth/sign_in`, Mastodon's mandatory login. A signed-in user goes on to
  their home timeline.
- The step runs `tootctl settings registrations close`, so nobody can sign up. The Owner
  invites people or opens sign-ups with approval.
- The Owner password is shown in Maison's Credentials dialog (masked, with a copy button) and
  is never printed in the listing.
- The step is guarded on the stored value, so it never re-creates the account on a restart,
  an update or a restore.

## Alternatives considered

- AppShield in front of the whole app: rejected, because it breaks federation and the mobile
  apps (see above).
- `x-compose-app.secrets` for the Owner password: impossible without writing a password hash
  into the database.

## Data protection

All state is under `/DATA/AppData/mastodon/`: `config` (the image's nginx config, its keys and
every uploaded file), `pgdata` (PostgreSQL) and `valkey` (queues and feeds). The VAPID keys,
the Owner password and every generated secret are in the app's `.env`, which travels with the
app folder.
