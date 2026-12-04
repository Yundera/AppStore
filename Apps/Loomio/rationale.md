# Loomio — Rationale

## What exception is requested

None of the store's exceptions (no root on user folders, no host change, no lifecycle key, no
published port). This file records the design choices a reviewer would otherwise have to
reconstruct:

- **Login is Loomio's own**, with sign-up closed and an administrator created at install, not an
  AppShield gate.
- **An in-app router closes one sign-up path** that Loomio's own setting does not cover.
- **The web app and the worker are on `pcs`** although only the router is routed.
- **The stack is smaller than upstream's** (no Redis, no Haraka, no Hot Cell sidecar).

## Why it is necessary

**Own login, not AppShield.** Loomio exists so a group can discuss and vote: members and guests
invited by email must reach their threads and polls. Behind an AppShield gate only people with an
account on the box's SSO could get in, which makes Loomio a one-person app. Loomio's own login is
mandatory for everything that is not deliberately public, so it is the gate (`auth-default`,
second form).

- Sign-up is closed with Loomio's documented `FEATURES_DISABLE_CREATE_USER=1`: a registration is
  accepted only with an invitation or a group join link created by a member.
- The administrator is created by the `admin-account` started step through Loomio's documented
  CLI (`rails runner`, which its deployment guide uses to manage users), with a generated
  password (`LOOMIO_ADMIN_PASSWORD`, shown under Credentials, changeable from Maison by the same
  CLI). The User model hashes the password; nothing is written into the database by hand. The
  account is created with its email verified, so the owner signs in with email + password at once
  and no email is ever needed for that. Before the step runs there is no account at all, so there
  is nothing to claim.
- Nothing is public as shipped. A group admin can later make a group *open*, and its threads are
  then readable without signing in: that is the owner's choice per group, like publishing.
  `FEATURES_EXPLORE_PUBLIC_GROUPS` is left unset, so there is no public directory of groups.

**Router (`in-app-router`).** Loomio's "start a trial" endpoint (`POST /api/v1/trials`, form at
`/try`) creates a user and a group for any email address and is not covered by
`FEATURES_DISABLE_CREATE_USER` (3.18.0, `Api::V1::TrialsController`). With the SMTP relay, the
person at that address could then request a sign-in code and get in. `loomio-router` (nginx, the
route's service) answers `^~ /api/v1/trials` with 404 and sends `/try` to `/`; nginx matches the
normalised path, so no spelling of it reaches the app. Everything else, including the `/cable` and
`/collab_server` websockets, is proxied to the app with the headers the in-app-router item lists.

**`pcs` for the app and the worker.** Both send mail through the box's SMTP relay (`smtp`, on the
shared network): the worker sends invitations and notifications, the app may send directly. Neither
is a route's service; the database is on `loomio-internal` only.

**Smaller than upstream.**
- *Redis*: upstream marks it optional. Without `REDIS_CACHE_URL` Loomio keeps its cache and
  realtime pub/sub in PostgreSQL (`solid_cache`, `solid_cable`); the job queue is there in any case.
  One stateful service fewer.
- *Haraka* (reply by email) needs inbound port 25 and a public MX: not shipped; the tips say
  replies are made on the site.
- *Hot Cell* (3.18.0's optional media-processing sandbox): upstream documents that without
  `HOTCELL_ROOT` media is processed in-process as before. It needs a shared socket volume, a
  `network_mode: none` container and `group_add`; left for a later version of the listing.

## Mitigations

- Generated secrets for the Rails key base, the database and the administrator, one per purpose.
- The router is the only routed service; the app publishes no port; the database is app-private.
- Demo groups (example groups and accounts prepared in the background) are off
  (`LOOMIO_DISABLE_DEMO_GROUPS=1`).
- Memory limits on every service.

## Alternatives considered

- **AppShield in front of everything:** locks out the invited members the app is for.
- **AppShield only on `/try` and `/api/v1/trials`:** there is nothing to let through there, so a
  plain 404 in the router is simpler.
- **Sign-in by emailed code only:** would make the first sign-in depend on working mail.

## Data protection

All state is under `/DATA/AppData/loomio/`: `db/` (PostgreSQL: accounts, groups, threads, polls,
votes, the job queue, cache), `storage/` (attachments, avatars, covers) and `uploads/` (older-style
uploads). It survives uninstall and reinstall. The admin step does nothing once a verified
administrator exists in the database, so restored data keeps its own accounts and passwords.
