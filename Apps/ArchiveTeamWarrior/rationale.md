# ArchiveTeam Warrior — rationale

## Image pinned by digest, amd64 only

ArchiveTeam publishes `atdr.meo.ws/archiveteam/warrior-dockerfile` only as `latest`: the registry
serves no version tags (the image's own `version` label, e.g. `20261209.01`, is not a tag) and
does not list its tags. The listing therefore pins the image by content digest,
`…@sha256:5bd365a8…`, which is the `20261209.01` build of 2026-12-09 (revision `95ce4ad`).
`x-compose-app.version` carries that label.

That build is a single-platform amd64 image. There is no arm64 variant under that name, so
`architectures` lists only `amd64`.

## The Warrior updates its own code

At startup and while running, the Warrior fetches the newest `warrior-code2` and the current
project scripts (from ArchiveTeam's GitHub, under `/home/warrior/projects/<project>/`). ArchiveTeam
requires this, because the tracker refuses outdated clients. The pinned image only fixes the base
(Python, `wget-at`, the runner). The code that runs drifts with upstream, as in every Warrior
install. Upstream also recommends Watchtower to keep the image itself current. The store does
that by moving the digest pin, and this listing does not run Watchtower.

## What is persisted, and what is not

- `/home/warrior/projects` → `/DATA/AppData/archiveteam-warrior/projects`: `config.json`
  (nickname, selected project, concurrent items, the warrior id the HQ assigns) and the project
  scripts the Warrior downloads. This is all of the app's state.
- `/home/warrior/data` is **not** mapped. It holds the items in flight and `warrior.log`, and the
  image ships its `wget-at` binaries there (`data/wget-at*`, created at build time). A bind
  mount would hide them and break every project. An item cut short by a restart is not lost: the
  tracker hands it out again after its claim times out. Nothing the user creates is kept there.

## Container user

The Warrior runs as the image's user, uid 1000 (`warrior`), and writes only
`/DATA/AppData/archiveteam-warrior/projects`. That folder is declared under `folders` with owner
1000. The image's `/etc/sudoers` gives that user passwordless sudo *inside* the container. The
listing adds no capability, no privilege and no host namespace, so this gives no access to the
host. The user cannot reach a shell in the container from the web UI.

## Login

The Warrior's web UI has no login of its own except an optional HTTP basic auth
(`HTTP_USERNAME` / `HTTP_PASSWORD`), which stays off. The AppShield gate is the only routed
service and signs the user in with the box's single sign-on (with its generated password where
there is none). The Warrior is on the app's own network only and publishes no port, so it cannot
be reached around the gate.

## Network use

The Warrior only makes outbound connections: to ArchiveTeam's tracker and HQ, to the sites being
archived, and to ArchiveTeam's upload targets (rsync/HTTP). It needs no published port and works
behind NAT or the tunnel. The description and tips say before install that downloads are made
from the server's own IP address, which the archived sites see.

## Resources

Measured on a test PCS: about 30 MB idle and about 55 MB while working on two items of
"ArchiveTeam's Choice". The 1G limit leaves room for projects with larger items. `cpu_shares: 30`
(background service), because the Warrior is batch work that should yield to interactive apps.
