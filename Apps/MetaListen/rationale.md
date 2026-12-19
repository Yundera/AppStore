# MetaListen — Rationale

MetaListen is the music sibling of MetaWatch and ships the same self-contained
stack; it takes the same exceptions for the same reasons. `Apps/MetaWatch/rationale.md`
is the longer version of each argument below.

## What deviation / exception is being requested

1. **Five services run as `user: 0:0` (root):** `metalisten-core`,
   `metalisten-search`, `metalisten-share` and its two transport plugins
   (`metalisten-share-ipfs`, `metalisten-share-torrent`). The user-facing service
   (`metalisten-app`) does **not**.
2. **Two services sit on the shared `pcs` network without a route:**
   `metalisten-share-ipfs`, and `metalisten-search` besides its own route.
3. **The app fetches third-party content** from a public peer-to-peer network.
4. **Three route names do not start with the app id:** `core-metalisten`,
   `search-metalisten` and `share-metalisten`, the dashboards of the app's own
   meta-core, meta-search and meta-share, gated by their own sign-in rather
   than AppShield.

Not an exception, but a reviewer will notice: **there is no AppShield gate.**
`auth-default` passes on the app's own mandatory sign-in (the onboarding case in
GUIDELINES.md › Authentication), and `appshield-wiring` is n/a.

No volume reaches outside `/DATA/AppData/$AppID/`. The app mounts none of
`/DATA/Documents`, `/DATA/Downloads`, `/DATA/Media` or `/DATA/Gallery`, and
reads no other app's data.

## Why it is necessary

**Root is about one shared folder, not privilege.** The transport hull and its
two plugins are three containers writing one `share-data` folder (a plugin
promotes a finished download into the hull's cache with a single rename), so
they must agree on a uid; the images run as root, and the search peer and the
core follow the same images MetaWatch ships. meta-core runs as its image
expects. None of the five is reachable from a browser except through its own
sign-in gate (below). `metalisten-app` — the service a browser uses, and the
only one parsing user input — is unprivileged (`$PUID:$PGID`) with its own
private data dir.

This core is deliberately **not `privileged`**, unlike the standalone MetaCore
app: it runs with `ENABLE_FILE_WATCHER=false`, mounts no media and performs no
mounts.

**No host port is published.** The libp2p peers dial out only: browsing, search
and playback work behind CGNAT or the mesh tunnel, and the box seeds nothing
back.

**`pcs` without a route is for app-to-app reach, not browser reach.** The two
libp2p peers join the shared network so they can find a co-located MetaGateway
— a companion app on the same box — by mDNS. Cross-host discovery rides the
public DHT and needs no shared network.

**Why no AppShield: sign-in already lives on the app's core.** Since meta-listen
1.11 every sign-in, sign-up and sign-out happens on the core's own pages
(`core-metalisten`), and the app refuses to boot without `META_CORE_AUTH=on`.
A gate in front would ask for a second, different login, and Maison registers
OIDC callbacks for the first route's host only, so it could not cover the
core's sign-in route anyway. The same holds for the three dashboards.

**The content behaviour is the product.** MetaListen discovers and plays what
other peers publish. It ships no indexer, no tracker and no content of its own,
and it is disclosed in the app `description`. YouTube-sourced tracks play in the
official YouTube IFrame player in the browser; the server never fetches them.

**The three dashboard routes are where the box's owner administers MetaListen**:
the core's (sign-in, invites, Reports inbox, accounts, roles), the search peer's
(discovery and its peers) and the transport hull's (cache, seeds, plugins).
They are named `<role>-metalisten`, not `metalisten-<role>`, as for MetaWatch:
`metacore-`, `metasearch-` and `metashare-` hosts belong to the standalone
MetaMesh apps, and neither form can take another app's host.

All three gate themselves (`AUTH_GATE=enforce`, meta-core ≥ 3.4 /
meta-search ≥ 1.9 / meta-share ≥ 2.15): a request that arrives through a proxy
(it carries `X-Forwarded-For`) must sign in with a MetaMesh key, admin pages
need an admin role (all of meta-share's do; only its peer surface, bytes by
CID, stays open), and the app-internal routes (`sign-claims`, `aead-key`, the KV
and WebDAV APIs) refuse a proxied request whatever its credential. Siblings on
`metalisten-internal` send no such header and are never gated.

**The core and the hull are routed through `metalisten-edge` (nginx) and stay
off `pcs`.** Each advertises itself over UDP multicast on every network it
joins, and other MetaMesh apps on `pcs` find their core and transport that way;
on `pcs` these would become theirs too. The edge always sets
`X-Forwarded-For`, so nothing reaches either through it ungated.

## Security mitigations in place

- **The app's sign-in is mandatory and default-deny.** Every route needs a
  token issued by the app's core unless it is on a short, explicit open list
  (meta-listen `src/routes/mod.rs` `open_routes()`): health, app config and the
  neighbour list, the session exchange and renewal steps (each proves a key or
  an existing core session), the app shell and its static files, and cover art
  by content hash. The catalogue, search, playback bytes, library and every
  account route stay behind the token. The Subsonic API (`/rest/*`) checks a
  per-profile app password on every call instead. `ANONYMOUS_READ` (guest
  browsing) is off and not set by this compose. A profile is a secp256k1 keypair: signing in means signing a challenge
  in the browser, and the secret key never reaches the server. Sign-out is real
  (tokens are revoked server-side), not just a cleared cookie.
- **The first profile is the admin; later ones need an invite.** The first visit
  creates the admin profile (the accepted onboarding case), and `tips` tell the
  owner to open the app right after install. After that there is no open
  sign-up: a new profile needs an invite from the core's Invites page.
- **The attack surface is the unprivileged app plus three self-gated
  dashboards.** The core and the hull are reached only through the nginx edge;
  the two transport plugins only from inside the app's own network.
- **Memory is capped on every service** (`deploy.resources.limits.memory`) — 2 G
  on the IPFS tier, 1 G each on the transport hull, the BitTorrent tier and
  discovery, 768 M on the core, 512 M on the app, 64 M on the edge.
- **All images are version-pinned**; none uses `:latest`.
- **The cache is bounded to one directory** (`share-data`), disclosed in
  `tips.before_install` so the owner knows what grows and where to clear it.
