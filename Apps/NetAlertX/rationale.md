# NetAlertX — Rationale

## What exception is requested

The `netalertx-app` service runs with **`network_mode: host`** and, after `cap_drop: [ALL]`,
adds exactly these capabilities:

| Capability | Why |
| --- | --- |
| `NET_RAW` | raw sockets for `arp-scan`, `nmap`, `nbtscan`, `traceroute` and zero-conf discovery |
| `NET_ADMIN` | interface access for the same scanners |
| `NET_BIND_SERVICE` | `nbtscan` binds a privileged port |
| `CHOWN`, `SETUID`, `SETGID` | the image's root entrypoint chowns `/data` and `/tmp` to `PUID:PGID`, then drops privileges to that user |

It is not `privileged`, does not use the host PID namespace, maps no devices and mounts
nothing outside its own app folder (`/DATA/AppData/netalertx/config` and `.../db`). The
scanners and web UI run as `$PUID:$PGID` once the entrypoint has dropped root.

This is the configuration upstream's own `docker-compose.yml` ships.

## Why it is necessary

Finding the devices on the LAN is what NetAlertX is for:

- **ARP scanning sends and reads raw layer-2 frames on the LAN interface.** From a Docker
  bridge network the container sees only the bridge, so it would list other containers and
  never a phone, laptop or IoT device on the user's network. `NET_RAW`/`NET_ADMIN` are what
  `arp-scan` needs to open those sockets at all.
- **Passive discovery (ARP, NBNS, mDNS) is broadcast and multicast**, which does not cross
  into a bridge network.

The image itself detects bridge networking at start and warns that scanning will not work.

## Mitigations

- **The web UI is not published.** `LISTEN_ADDR: host.docker.internal` (with `extra_hosts`
  mapping that name to `host-gateway`) binds NetAlertX's nginx to the Docker host-gateway
  address only, so port 20211 is not on the LAN or public interfaces.
- **The UI is behind AppShield.** The `netalertx` service is an AppShield gate on the shared
  network and the app's only route; it forwards to `host.docker.internal:20211`. It signs users
  in with the box's SSO, or with the generated `APPSHIELD_PASSWORD` where there is none. The
  same pattern as `Apps/HomeBridge` (host network, UI bound to the host-gateway), with the gate
  in the router's place.
- **The API port.** NetAlertX's Python API server (GraphQL/REST, port 20212) binds `0.0.0.0`
  in the image; the address is not configurable, so on host networking it is reachable on the
  server's interfaces. Every data and action endpoint requires `Authorization: Bearer
  <API_TOKEN>`; the token is generated per install (`NETALERTX_API_TOKEN` under
  `x-compose-app.secrets`), seeded into `app.conf`, and visible only behind the gate
  (*Settings → Core*). Unauthenticated, it serves only a banner
  (`GET /graphql`), the OpenAPI document and its Swagger page. The Tips disclose this port.
- No mounts outside the app folder, no host PID, no devices.

## Alternatives considered

- **Bridge network with routes only**: the UI works but the scanner only sees Docker's own
  bridge, so the app would never detect a device on the user's network — it would ship an app
  that cannot do its one job.
- **macvlan/ipvlan network**: needs the host's interface name and subnet, which differ on
  every box, and the host itself cannot reach a macvlan container without extra routes.

## Data protection

All state (`app.conf` with settings and the API token, and the SQLite database of devices,
events and sessions) lives under `/DATA/AppData/netalertx/`, which is archived on uninstall and
restored with the app. Logs and caches are in a tmpfs by upstream design.
