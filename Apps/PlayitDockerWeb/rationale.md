# PlayitDockerWeb — Rationale

## What exception is requested

Nothing in CONTRIBUTING.md needs an exception. This file records two choices that differ from
upstream's README:

1. **No host networking.** Upstream tells you to run the image with `network_mode: host` so the
   agent can reach services on `localhost`. Here the agent runs on the app's own bridge network,
   behind an AppShield gate, with `host.docker.internal` mapped to the host gateway.
2. **The agent container runs as root** (the image's default). It writes only to
   `/DATA/AppData/playitdockerweb/config` (rule D1).

## Why it is necessary

- Host networking would publish the web UI on port 8008 of every address of the box, with no
  login. Its `GET /config` returns the playit.gg agent secret, and whoever holds that secret
  controls the tunnels. So the UI is reached only through the gate (`no-published-web-port`,
  `auth-default`).
- The image's entrypoint runs `apt update` and `apt install` at start. It needs root and fails
  harmlessly (the `playit` package is not in its apt sources; the agent is baked into the image at
  `/usr/local/bin/playit`, version 2.1.0).

## Mitigations

- Tunnels still reach the box's game servers: a playit.gg tunnel's local address is
  `host.docker.internal:<port>`, where `<port>` is a port another app publishes on the server (for
  example Factorio's `34197/udp`). The tips say so.
- The agent container is on the app's private network only. Other apps on the shared `pcs`
  network cannot reach the unauthenticated UI on port 8008.
- Memory is capped (256M agent, 128M gate), and logs are bounded.

## Alternatives considered

- **Joining the agent to `pcs`** so tunnels could target containers by name. Rejected, because any
  other app on the box could then read the secret from port 8008.
