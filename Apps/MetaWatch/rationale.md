# MetaWatch — Rationale

## What deviation / exception is being requested

1. **Five services run as `user: 0:0` (root):** `metawatch-core`,
   `metawatch-search`, `metawatch-share` and its two transport plugins
   (`metawatch-share-ipfs`, `metawatch-share-torrent`). The user-facing service
   (`metawatch-app`) does **not**.
2. **One service sits on the shared `pcs` network without a route:**
   `metawatch-share-ipfs`.
3. **The app fetches third-party content** from a public peer-to-peer network.
4. **Three route names do not start with the app id:** `core-metawatch`,
   `search-metawatch` and `share-metawatch`, the dashboards of the app's own
   meta-core, meta-search and meta-share, gated by their own sign-in rather
   than AppShield.

Not an exception, but a change a reviewer will notice: **there is no AppShield
gate.** `auth-default` passes on the app's own mandatory sign-in (the onboarding
case in GUIDELINES.md › Authentication), and `appshield-wiring` is n/a. Why it
was removed is below.

No volume reaches outside `/DATA/AppData/$AppID/`. The app mounts none of
`/DATA/Documents`, `/DATA/Downloads`, `/DATA/Media` or `/DATA/Gallery`, and
reads no other app's data.

## Why it is necessary

**Root is about shared and inherited folders, not privilege.** The transport
hull and its two plugins are three containers writing one `share-data` folder
(the plugins promote a finished download into the hull's cache with a single
rename), so they must agree on a uid. That folder, and `search-data`, were
written by root on every install of MetaWatch 1.0.x, which this version
updates in place: an unprivileged uid would be refused its own cache on the
first start after the update. meta-core runs as its image expects. None of
the five is reachable from a browser. `metawatch-app` — the only service
reached by a browser, and the only one parsing user input — is unprivileged
(`$PUID:$PGID`) with its own private data dir.

Note this core is deliberately **not `privileged`**, unlike the standalone
MetaCore app. That app needs it for rclone remote mounts; MetaWatch's core runs
with `ENABLE_FILE_WATCHER=false`, mounts no media, and performs no mounts.

**No host port is published.** Up to 1.0.x MetaWatch published TCP 4003/4004
so remote peers could dial in, and so needed a public IP. Its libp2p peers now
dial out only: browsing, search and playback work behind CGNAT or the mesh
tunnel, and the box simply seeds nothing back.

**`pcs` without a route is for app-to-app reach, not browser reach.** The two
libp2p peers (discovery and the IPFS tier) join the shared network so they can
find a co-located MetaGateway — a companion app on the same box — by mDNS.
Neither is a route's service, so no browser can reach either through the
perimeter. Cross-host discovery rides the public DHT and needs no shared
network at all.

**Why no AppShield: a TV cannot get past it.** MetaWatch is a living-room app,
and a TV signs in by device pairing (OAuth 2.0 Device Authorization Grant,
RFC 8628): the TV shows a QR code and a short code, a phone that is already
signed in scans it and approves, and the TV receives a token of its own. That
works only if the TV can load the app and reach `/api/auth/device/start` and
`/api/auth/device/token`. Behind the gate it never gets that far: it lands on
the box's SSO page, which means typing an account (or a Google sign-in) with a
remote — exactly what pairing exists to avoid. Exempting the pairing paths does
not help either: the TV would hold a MetaWatch token but no gate cookie, so the
page, every API call and every poster would still bounce to the SSO.

The gate also cost MetaWatch elsewhere: an SSO redirect on cover images when the
cookie lapsed, a second login before the real one, and an `ALLOWED_PATHS`
exemption for the service-worker script (its `register()` fetch carries no
cookie, and a redirected worker script is a fatal error). With the gate gone the
exemption goes too. MetaWatch's MetaAppStore listing has shipped without a gate
since meta-watch gated itself; this brings the Yundera listing in line.

**The content behaviour is the product.** MetaWatch discovers and plays what
other peers publish. It ships no indexer, no tracker and no content of its
own, and it is disclosed twice before install: in the app `description` and in
`tips.before_install`.

**The three dashboard routes are where the box's owner administers MetaWatch.**
The core's dashboard holds the Reports inbox (what *Send diagnostics* files),
the accounts and their roles; the search peer's shows discovery and its
peers; the transport hull's shows the cache, the seeds and the transport
plugins. Without a public address there was no way to reach any of them, and
the in-app menu linked all three to Docker-internal hostnames a browser cannot
open.

They are named `<role>-metawatch`, not `metawatch-<role>`, at the owner's
request. `metacore-`, `metasearch-` and `metashare-` hosts belong to the
standalone MetaCore, MetaSearch and MetaShare apps of the MetaMesh store, and a `metawatch-core` host would
read as the same app with a suffix. The names start with neither, so neither
can take another app's host.

All three gate themselves (`AUTH_GATE=enforce`, meta-core ≥ 3.4 /
meta-search ≥ 1.9 / meta-share ≥ 2.15): any request that arrives through a
proxy (it carries `X-Forwarded-For`) must sign in with a MetaMesh key, admin
pages need an admin role (all of meta-share's do; only its peer surface,
bytes by CID, stays open), and the app-internal routes (`sign-claims`, `aead-key`, the KV and
WebDAV APIs) refuse a proxied request whatever its credential. Siblings on
`metawatch-internal` send no such header and are never gated. Checked on
2026-12-18 against meta-core 3.10.0 behind this nginx: `/health`, `/`,
`/api/auth/info` 200; `/api/stats`, `/api/identity/accounts`,
`/webdav-browser/` 401; `/webdav/` and `/api/kv/*` 404; the same calls from a
sibling, without the proxy, unchanged. AppShield is not used for the same
reason as on the app: it would ask for a second, different login, and Maison
registers OIDC callbacks for the first route's host only.

**The core and the hull are routed through `metawatch-edge` (nginx) and stay
off `pcs`.** meta-core advertises itself as `metamesh.core` over UDP multicast
on every network it joins, and most MetaMesh feeder apps find their core that
way rather than by a pinned URL. On `pcs` it would become their core too, which
MetaMesh's design forbids (one box's client core and a gateway's library core
meet only over the peer-to-peer swarm). The hull is kept off for the same
reason: transport plugins and consumers on `pcs` find meta-share by beacon.
The edge always sets `X-Forwarded-For`, so nothing reaches either through it
ungated.

## Security mitigations in place

- **The app's own sign-in is mandatory and default-deny.** Every route needs a
  bearer token unless it is on a short, explicit open list (meta-watch
  `src/routes/mod.rs` `open_routes()`): health and app config, the sign-in and
  enrolment steps (which prove a key or need an invite), the invite-link check,
  the two device-pairing endpoints, the app shell and its static files, and
  poster/backdrop artwork by content hash. The catalogue, search, playback
  bytes, library, progress and every account route stay behind the token.
  "Save file" uses a one-hour, one-file ticket minted by a signed-in user. A profile is a secp256k1
  keypair: signing in means signing a challenge in the browser, and the secret
  key never reaches the server. Sign-out is real (tokens are revoked
  server-side), not just a cleared cookie.
- **The first profile is the admin; later ones need an invite.** The first visit
  creates the admin profile (the accepted onboarding case), and `tips` tell the
  owner to open the app right after install. After that the app offers no open
  sign-up: a new profile needs an invite from a signed-in one.
- **Device pairing is built to be exposed.** The two open pairing endpoints hand
  out nothing on their own: a TV gets a token only after a signed-in user sees
  the request (with the device's label) on their phone and approves it. The
  code on screen expires in 5 minutes and is single-use; the TV also needs a
  256-bit device code it never displays, so reading the screen through a window
  is not enough. Pending requests are capped per client and overall. The token
  a TV receives is its own: signing it out (from the TV) touches no other
  device.
- **The app's attack surface is its unprivileged service plus three
  self-gated dashboards.** The core, the search peer and the transport hull
  are routed, each behind its own default-deny sign-in (above); the core and
  the hull only through an nginx edge. The two transport plugins are reachable
  only from inside the app's own network, and the IPFS tier's `pcs` attachment
  exposes nothing to the perimeter.
- **Memory is capped on every service** (`deploy.resources.limits.memory`), so a
  swarm peer that misbehaves cannot exhaust the host — 2 G on the IPFS tier,
  1 G each on the transport hull, the BitTorrent tier and discovery, 768 M on
  the core, 512 M on the app.
- **All images are version-pinned**; none uses `:latest`.
- **The cache is bounded to one directory** (`share-data`), disclosed in
  `tips.before_install` so the owner knows what grows and where to clear it.
