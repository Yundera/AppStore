# PeerTube — Rationale

## What exception is requested

- **Deliberately public pages** (`auth-default`, `auth-gate`): PeerTube's home page, search,
  "about this instance" page, and the channels and videos an owner publishes as *public* can be
  watched without signing in, and are served to other fediverse servers over ActivityPub.
- **The instance host follows `APP_HOST`** (`own-address`) although PeerTube writes it into its
  data.

## Why it is necessary

**Public pages:** PeerTube is a video platform: a public video exists to be found and watched by
people who have no account, from a shared link, an embed on another website, a search engine or
another PeerTube or Mastodon server. There is no setting that puts the read side behind the
login; a gate in front (AppShield) would break exactly that, plus embeds and federation (remote
servers fetch actors and videos and POST to the inboxes without a browser session).

**Instance host:** `PEERTUBE_WEBSERVER_HOSTNAME` is the address PeerTube builds every URL at,
and its login only hands the web client its OAuth credentials when the request's `Host` is
exactly that name (`GET /api/v1/oauth-clients/local` answers 403 otherwise,
`server/core/controllers/api/oauth-clients.ts`). It has to be the address the tile opens, which
is `APP_HOST`. Spelling it on the dot form as a "permanent identity" (the Synapse / Vaultwarden
exception) would make a box whose primary form is the dash one open the app on a host where
nobody can sign in. PeerTube also writes the host into the ActivityPub URL of every account,
channel and video it creates, and upstream only offers a repair script (`npm run update-host`)
for a change afterwards, so the tips tell the owner to keep the app on the address it was first
opened at.

## Mitigations

- **Nothing can be written without an account.** Sign-ups are closed: `signup.enabled` is
  `false` in PeerTube's defaults (`config/default.yaml`) and the image's docker config does not
  change it. It is deliberately not forced through an environment variable, which would override
  the admin page and stop the owner from opening sign-ups later. The only account is `root`,
  created on the first start with a generated password through PeerTube's documented
  `PT_INITIAL_ROOT_PASSWORD` (`PEERTUBE_ROOT_PASSWORD`, shown under Credentials, changeable from
  Maison through the documented `npm run reset-password -- -u root`). There is no default
  password and no first-visit onboarding, so there is no window in which anyone could claim the
  instance.
- **Only published content is public.** Unlisted, private and internal videos, drafts, the user
  library, the settings and the admin area all require the login; private and internal video
  files are served only to a signed-in viewer allowed to see them
  (`static_files.private_files_require_auth`, on by default).
- **Heavy or risky features stay at their safe upstream defaults:** live streaming off (and its
  RTMP port unpublished), video import from URLs and torrents off, remote runners off, video
  studio and transcription off.
- The database and Redis are on the app's internal network only; the PeerTube process runs as
  its own `peertube` user; no published port, no extra capabilities, no Docker socket. Memory
  limits 2G (PeerTube with transcoding), 512M (database) and 256M (Redis).

## Alternatives considered

- **AppShield in front:** hides public videos from the people they are published for and blocks
  embeds and federation; PeerTube's own login already guards every write.
- **First-visit onboarding:** PeerTube has none; `PT_INITIAL_ROOT_PASSWORD` is how it documents
  choosing the administrator's password.
- **Turning federation off** (`federation.enabled: false`): possible, but federation is a core
  feature; remote content only arrives for what the owner follows.
- **The upstream nginx + certbot containers:** they publish 80/443 and manage certificates,
  which the PCS proxy already does; PeerTube's docker guide lets another proxy take their place.

## Data protection

All state lives under `/DATA/AppData/peertube/`: `data/` (videos, HLS playlists, thumbnails,
captions, avatars, torrents, plugins, logs), `config/` (settings changed in the admin page),
`db/` (PostgreSQL: accounts and their keys, channels, videos, comments, settings) and `redis/`
(pending jobs). It survives uninstall and reinstall. `PT_INITIAL_ROOT_PASSWORD` is read only when
the database has no user, so a restored backup keeps its own accounts and passwords. Only
`data/tmp/`, `data/cache/` and `data/logs/` are excluded from backups; PeerTube recreates them
on start.
