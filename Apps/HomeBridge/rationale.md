# Homebridge — Rationale

## What exception is requested

The `homebridge` service runs with **`network_mode: host`**: it shares the host's network
namespace instead of having its own. It adds no capability, is not privileged, and does not
use the host PID namespace. It runs as root (the image's default) and touches only its own
app folder, `/DATA/AppData/homebridge/data`.

## Why it is necessary

Pairing with Apple Home is what Homebridge is for, and HomeKit reaches a bridge in two ways
that a Docker bridge network cannot carry:

- **Discovery is mDNS/Bonjour multicast on the LAN.** The Home app lists a bridge only when it
  sees the bridge's `_hap._tcp` advertisement. Multicast sent from a container on a Docker
  bridge never leaves that bridge, so the bridge is invisible and cannot be added. HomeKit
  offers no way to add a bridge by IP address.
- **The advertisement names the address to dial.** Apple devices then connect to the bridge's
  HAP port at the address in the advertisement. From a bridge network that is the container's
  private address, which the LAN cannot reach.

Homebridge's own Docker documentation requires host networking for these reasons.

## Mitigations

- **The web UI is not published.** Homebridge binds its UI to the Docker host-gateway address
  only (`"host": "host.docker.internal"` in the seeded `config.json`, with `extra_hosts`
  mapping that name to `host-gateway`), so port 8581 is not on the LAN or public interfaces.
  It is reached through `homebridge-router`, an nginx service on the shared network that is
  the app's only route, the same pattern as `Apps/WireGuardEasyHost`.
- **The UI has a mandatory login.** The first visit runs Homebridge's setup wizard, which
  creates the administrator; the wizard closes once that account exists, and further users
  can only be added by an administrator.
- **What is listening on the host:** the HomeKit (HAP) port, chosen at random between 51000
  and 52000 at first start, and mDNS on 5353/udp. HAP is end-to-end encrypted and accepts
  only devices paired with the bridge's setup code, which is generated at first start
  (nothing is hardcoded in the listing). Child bridges a user adds open further HAP ports in
  the same range.
- No `privileged`, no `cap_add`, no devices, no mounts outside the app folder.
- The Homebridge UI includes a terminal (a root shell in the container, used to install
  plugin dependencies), available to signed-in administrators only. Without capabilities
  it can open sockets on the host's network but cannot reconfigure it.

## Alternatives considered

- **Bridge network with routes only** (as `Apps/HomeAssistant` does): the UI works, but the
  bridge can never be discovered, so it can never be added to Apple Home. That would ship an
  app that cannot do its one job.
- **Publishing the HAP port and relying on the host's Avahi** (`advertiser: avahi` through
  `/var/run/dbus`): depends on Avahi running on the host, mounts a path outside `/DATA`, and
  the HAP port is random per bridge. More fragile and more exposure than host networking.

## Data protection

All state (config, pairings, accessory cache, plugins, UI users) lives under
`/DATA/AppData/homebridge/data`, which is archived on uninstall and restored with the app.
