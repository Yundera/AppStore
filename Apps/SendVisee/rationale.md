# SendVisee — Rationale

## What exception is requested

1. **A deliberately public part.** A recipient's download page and what it loads are
   reachable without a login. Everything else (the upload page, the upload websocket and
   API, the owner's delete / password / settings calls) is behind the AppShield gate.
2. **The backend runs as the image's own user `1000:1000`**, not `$PUID:$PGID`.

## Why it is necessary

1. Send's whole purpose is to hand a link to someone who has no account on this server.
   Behind the gate, every link would send the recipient to a sign-in they cannot pass.
   The link itself is the credential: a random file id plus the decryption key in the
   URL fragment (which never reaches the server), optionally with a password, and an
   expiry by download count and by time chosen by the uploader.
2. The image is built around its `app` user (uid 1000): `/app` and its files are owned
   by it. The only thing it writes on the host is `/uploads`, which is declared under
   `folders` with that owner, so it is the image's documented user touching only its own
   app folder.

## Mitigations

- **Four public locations** in `sendvisee-router`, matched on nginx's normalised path:
  - `^/download/` — the download page (Send answers only `/download/<file id>`);
  - `^/api/(download|exists|metadata)/` — what that page calls to fetch the encrypted
    file and its encrypted metadata (Send answers only with a file id);
  - `/error`, `/unsupported/…`, `/app.webmanifest` — pages and the manifest the download
    page may load;
  - `^/<one segment>.(js|css|svg|png|ico|woff2?|txt|json)$` — the built front end, flat
    files in Send's `dist/`.

  Everything else goes to the gate: `/`, `/api/ws` (the upload websocket),
  `/api/upload`, `/api/filelist/`, `/api/delete|password|params|info/`, `/config`,
  `/__version__`. nginx resolves `..` and `%2F` before matching, so a path such as
  `/download/%2e%2e/api/ws` is matched as `/api/ws` and gated.
- None of the public routes can create a file. Deleting a share or changing its settings
  needs the owner token Send gives only to the uploader's browser, and those calls are
  gated as well.
- `sendvisee-backend` and `sendvisee-redis` are on the app-internal network only: no
  route, no published port, not on `pcs`.
- Resource limits: router 64M, gate 128M, backend 512M, Redis 128M.

## Alternatives considered

- **Everything behind the gate.** Safe, but every share link would then demand a login
  on this server, which defeats sharing.
- **AppShield as the route's service with `ALLOWED_PATHS`.** Download traffic would go
  through the gate's proxy and the exemption would follow the gate's path rules; the
  router keeps the public list explicit and readable (same choice as `Apps/Jirafeau`).
- **Send's own Firefox Accounts login.** It depends on Mozilla's account service, and
  without it Send has no login at all.

## Data protection

The encrypted file contents are in `/uploads`
(`/DATA/AppData/sendvisee/uploads`); their metadata (owner token, nonce, download
counter, expiry) is in Redis, persisted with an append-only file in
`/DATA/AppData/sendvisee/redis`. Both survive uninstall and restore; a share link made
before an uninstall still downloads after the restore.
