# Matterbridge — Rationale

## What exception is requested

The `matterbridge-app` service runs with **`network_mode: host`**: it shares the host's
network namespace instead of having its own. It adds no capability, is not privileged, and
does not use the host PID namespace. It runs as root (the image's default) and touches only
its own app folder, `/DATA/AppData/matterbridge`.

## Why it is necessary

Pairing with a Matter controller is what Matterbridge is for, and Matter reaches a bridge in
two ways that a Docker bridge network cannot carry:

- **Discovery is mDNS multicast on the LAN** (`_matterc._udp` while commissioning,
  `_matter._tcp` once paired). Multicast sent from a container on a Docker bridge never
  leaves that bridge, so controllers never see the bridge.
- **The advertisement names the addresses to dial**, mostly IPv6 link-local and ULA
  addresses of the LAN interface. From a bridge network those are the container's private
  addresses, which the LAN cannot reach.

Matterbridge's own Docker documentation (README-DOCKER.md) states that the container must
have full access to the host network for mDNS and the Matter protocol.

## Mitigations

- **The web UI is not published.** The frontend is started with
  `--bind host.docker.internal` (`extra_hosts` maps that name to `host-gateway`), so port
  8283 listens on the Docker host-gateway address only, not on the LAN or public interfaces.
  It is reached through the `matterbridge` AppShield gate, which is the app's only route —
  the same pattern as `Apps/HomeBridge` and `Apps/WireGuardEasyHost`.
- **The UI is behind a mandatory login**: the AppShield gate (the box's SSO, or the
  generated app password where there is none).
- **What is listening on the host:** the Matter port, UDP 5540 (plus one port per child
  bridge a user adds), and mDNS on 5353/udp. Matter sessions are encrypted; commissioning
  needs the bridge's passcode, which Matterbridge generates at random on first start and
  keeps in its storage (nothing is hardcoded in the listing), and once paired only the
  controllers holding the fabric's certificates are accepted.
- No `privileged`, no `cap_add`, no devices, no mounts outside the app folder.

## Alternatives considered

- **Bridge network with routes only**: the UI works, but the bridge can never be discovered,
  so it can never be paired with a controller. That would ship an app that cannot do its
  one job.
- **Publishing 5540/udp only**: Matter discovery still needs the mDNS advertisement on the
  LAN with the host's addresses, which a published port does not provide.

## Data protection

All state (plugins and their config, Matter storage with fabrics, passcode and settings, and
certificates) lives under `/DATA/AppData/matterbridge`, which is archived on uninstall and
restored with the app.
