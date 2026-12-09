# WatchYourLAN — Rationale

## What exception is requested

The `watchyourlan-app` service runs with **`network_mode: host`** and, after `cap_drop: [ALL]`,
adds exactly two capabilities:

| Capability | Why |
| --- | --- |
| `NET_RAW` | `arp-scan` opens a raw packet socket to send and read ARP frames on the scanned interface |
| `DAC_OVERRIDE` | the app (root) rewrites `config_v2.yaml` when settings are saved on its *Config* page; that file is seeded by Maison under Maison's own owner, so without this capability the save fails with "permission denied". It is part of Docker's default set; the only writable mount is the app's own folder |

It runs as root (the image has no other user, and a non-root process does not get the added
capabilities). It is not `privileged`, does not use the host PID namespace, maps no devices and
mounts nothing outside its own app folder (`/DATA/AppData/watchyourlan/data`).

Host networking is what upstream documents as required ("WYL needs 'host' network mode to
work", upstream `docker-compose-auth.yml`).

A `setup` step runs the app's own pinned image once on the host network
(`ip -4 route show default`, read-only) to learn the name of the interface to scan. It changes
nothing on the host.

## Why it is necessary

Finding the devices on the LAN is what WatchYourLAN is for. ARP scanning sends and reads raw
layer-2 frames on the LAN interface. From a Docker bridge network the container sees only the
bridge, so it would list other containers and never a phone, laptop or IoT device on the
user's network.

## Mitigations

- **The web UI is not published.** `HOST: host.docker.internal` (with `extra_hosts` mapping
  that name to `host-gateway`) binds WatchYourLAN's web server to the Docker host-gateway
  address only, so port 8840 is not on the LAN or public interfaces. It is set as an
  environment variable, which takes precedence over the app's config file, so a change on the
  app's *Config* page cannot widen it.
- **The UI and API are behind AppShield.** WatchYourLAN has no login of its own. The
  `watchyourlan` service is an AppShield gate on the shared network and the app's only route;
  it forwards to `host.docker.internal:8840`. It signs users in with the box's SSO, or with the
  generated `APPSHIELD_PASSWORD` where there is none. The same pattern as `Apps/NetAlertX`.
- Every other capability is dropped. No mounts outside the app folder, no host PID, no devices.

## Alternatives considered

- **Bridge network with routes only**: the UI works but the scanner only sees Docker's own
  bridge, so the app would never detect a device on the user's network.
- **macvlan/ipvlan network**: needs the host's interface name and subnet, which differ on
  every box, and the host itself cannot reach a macvlan container without extra routes.

## Data protection

All state (`config_v2.yaml` with settings, and the SQLite database `scan.db` of hosts and
their history) lives under `/DATA/AppData/watchyourlan/data`, which is archived on uninstall and
restored with the app.
