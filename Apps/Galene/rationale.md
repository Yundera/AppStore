# Galène — Rationale

Galène 1.2.1, one container: the web client, signalling, the SFU and Galène's built-in
TURN server. One room (`main`) is created with a generated operator login.

## What exception is requested

1. **A community-built image.** Galène publishes no container image.
   `ghcr.io/foss-for-all/galene:1.2.1` is built by FOSS for All
   (github.com/foss-for-all/galene-docker), not by the Galène author.
2. **Published ports, and `requires: [public-ip]`.** One port, UDP and TCP
   (`GALENE_TURN_PORT`, picked by Maison — see *Ports* below): Galène's
   built-in TURN server, which carries every participant's audio and video. Neither is
   HTTP; the web client, the API and the WebSocket go through the platform's proxy to
   port 8443.
3. **A deliberately public part.** The landing page (`/`, a "join a group" form, no group
   listed) and each group's login box open without a login, and an invitation link lets
   its holder into one group without a password until it expires.
4. **No healthcheck.**
5. **A single file mounted into the image's static directory** (`favicon.ico`).

## Why it is necessary

1. Upstream ships source only (git tags `galene-X.Y.Z`) and the store does not build
   images. Every published image was compared (registry API, 2026-12-09):
   - `foss-for-all/galene` (GHCR): amd64 + arm64, version tags built from the upstream
     tag (`ARG GALENE_REF=galene-1.2.1`), rebuilt every week by GitHub Actions (last run
     2026-12-07, Go 1.27.4). Its `galene` binary carries Galène 1.2.1's dependency set
     (pion/webrtc v4.2.20, pion/ice v4.4.2). It also bundles MediaPipe, see below.
   - `skobkin/galene-docker` (GHCR, Docker Hub): amd64 + arm64, built from the upstream
     tag with OCI labels naming it (1.2.1 = commit 6d9338e), but its release check has
     not picked up 1.2.2 (released 2026-11-09) and the repository has not moved since
     2026-10-19. No MediaPipe.
   - `valentt/galene` (Docker Hub): amd64 + arm64, but its tags are build hashes with
     no published source, and the binary is Galène 1.0's dependency set (pion/webrtc
     v4.1.3), from June 2026. Its image also ships an open demo group.
   - Everything else on Docker Hub is amd64 only or several years old.
   Galène 1.2.2 has no release-tagged build anywhere yet; 1.2.1 is the newest release
   available as an image.
2. Media cannot go through an HTTP reverse proxy. The container is on a bridge network,
   so the addresses Galène itself announces are private and unreachable; the TURN server
   is told the box's public IPv4 (`-turn ${APP_PUBLIC_IPV4}:${GALENE_TURN_PORT}`), browsers allocate a
   relay on it, and the relay hands the media to Galène inside the container. Behind NAT
   or the mesh tunnel the app installs but nobody sees or hears anyone, hence
   `requires: [public-ip]` and the `needs-public-ip` tag.
3. Videoconferencing is for people without an account: the operator invites a guest
   with a link, the guest opens it and is in. That needs the group page to be reachable.
4. The image is distroless (no shell, no `wget`), and Galène has no health subcommand.
5. Galène ships no favicon, and without one the first load of every page logs a 404 in
   the browser console (`clean-boot`). The file is the app's icon, seeded into the app
   folder and mounted read-only.

## Mitigations

- **Login.** No group is open as shipped. `groups/main.json` has one user, `admin`,
  with the `op` permission and a bcrypt hash of `GALENE_ADMIN_PASSWORD` (generated,
  shown in Credentials); there is no `wildcard-user`, so any other name or password is
  refused. The image's `groups/` is empty and is replaced by the app's own folder.
  `main.json` is re-rendered by Maison on every up (`files`, `ensure: always`), so a
  password changed from the Security tab takes effect (Galène re-reads a group file when
  it changes). Group definitions are Galène's documented configuration (galene.md,
  "Group definitions"); nothing is written into its storage.
- **Invitation links** are created only by the operator (`unrestricted-tokens` is off),
  expire (the Invite dialog proposes two days) and can be revoked (`/revoke`). They grant `present` and
  `message` in that one group, never `op`.
- **Administration.** `data/config.json` defines no administrator, so the
  administrative API (`/galene-api/`, used by `galenectl` and the statistics page)
  answers 401, and `writableGroups` is off: groups cannot be changed over HTTP.
- **TURN.** Galène's TURN credentials are random per start and are sent only to a
  client that has joined a group (the `joined` message), never on an open page.
- **Ports.** The TURN port is a host port (`x-compose-app.host-ports`): Maison picks a
  free one at install and keeps it, so it cannot collide with OpenVPN or WireGuard on
  the same box (1194 is Galène's default and OpenVPN's too). Galène is told the port
  through `-turn` and the browsers through Galène, so nothing depends on its number.
  1194 remains the fallback on a platform that does not pick host ports.
- **HTTPS.** Galène runs in plain HTTP (`-insecure`) on the app network only; the
  platform terminates TLS. `proxyURL` is set to `https://` with no host, so the
  WebSocket URL Galène hands the client is `wss://` on whatever address the page was
  opened at (dash, dot or alias names alike).
- **Resources.** One service, 512M memory limit, CPU weight 80.

## Alternatives considered

- **Host networking** (what Galène's author and the image READMEs suggest for Docker):
  refused by the store's permissions rule. TURN on a published port does the same job
  from a bridge network.
- **A UDP port range or a single multiplexed UDP port (`-udp-range`)**: Galène has no
  option to announce a public address for its own candidates, so on a bridge network
  those ports would be announced on the container's private address and never reached.
- **A separate coturn**: Galène already has a TURN server, and an external one would add
  a second service and a shared secret for no gain.
- **`proxyURL` set to `APP_URL`**: pins the WebSocket to the primary host, which breaks
  the page when it is opened at an alias (Galène refuses a WebSocket whose `Origin` is
  another host).
- **AppShield in front**: guests with an invitation link could no longer join.
- **Building the image in the listing**: not allowed by the store.

## Data protection

- All state is under `/DATA/AppData/galene/`: `groups/` (group definitions), `data/`
  (`config.json`, invitation tokens in `var/tokens.jsonl`), `recordings/` (only for a
  group the owner sets `allow-recording` on; off in `main`). Chat history is never
  written to disk (Galène keeps it in memory for four hours).
- No user folder is mounted.

## Known limits (only a test on a public-IP server can confirm)

- Media through the built-in TURN relay from a bridge network: the relay reaches Galène
  inside the container and Galène answers it as a peer-reflexive candidate. Galène's
  own manual describes `-turn <address>:<port>` for a server behind NAT with port
  forwarding, which is this setup, but it has not been run on a PCS yet.
- The TURN port (Settings › Ports) must be open (UDP and TCP) in the server provider's
  firewall.
- TURN is IPv4 only (Galène's built-in server). On a box with no public IPv4 the TURN
  address falls back to the app's host name.
