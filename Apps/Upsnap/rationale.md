# UpSnap — Rationale

## What exception is requested

The `upsnap-app` service runs with **`network_mode: host`** and, after `cap_drop: [ALL]`,
adds exactly one capability, **`NET_RAW`**. It also sets `no-new-privileges`. It is not
`privileged`, does not use the host PID namespace, maps no devices, and mounts nothing outside
its own app folder (`/DATA/AppData/upsnap/pb_data`). It runs as root, the image's default.

This is the configuration upstream's own `docker-compose.yml` ships (`network_mode: host`,
`cap_drop: ALL`, `cap_add: NET_RAW`).

## Why it is necessary

Waking devices on the LAN is what UpSnap is for:

- **A Wake-on-LAN magic packet is a layer-2/UDP broadcast on the local network.** A broadcast
  sent from a container on a Docker bridge network stays on that bridge and never reaches a
  sleeping computer on the user's LAN. Upstream's compose says it plainly: "host is required
  for WOL magic packets".
- **`NET_RAW`** is what UpSnap's status checks need: privileged ICMP ping (the default,
  `UPSNAP_PING_PRIVILEGED=true`), the `nmap` network scan that discovers devices, and the
  ARP-based IP tracking. Without it a root process has no raw sockets after `cap_drop: ALL`.

## Mitigations

- **The web UI is not published.** `UPSNAP_HTTP_LISTEN: host.docker.internal:8090` (with
  `extra_hosts` mapping that name to `host-gateway`) binds UpSnap to the Docker host-gateway
  address only, so port 8090 is not on the LAN or public interfaces.
- **Two logins.** The `upsnap` service is an AppShield gate on the shared network and the
  app's only route; it forwards to `host.docker.internal:8090` and signs users in with the
  box's SSO, or with the generated `APPSHIELD_PASSWORD` where there is none. Behind it,
  UpSnap's own login stays on: its administrator (a PocketBase superuser) is created at
  install with a generated password (`UPSNAP_ADMIN_PASSWORD`, shown under *Credentials*)
  through UpSnap's documented CLI, every page needs a login, and only the administrator can
  add users. Upstream advises against
  exposing UpSnap to the open web because a device's shutdown command is a shell command;
  the gate means the public internet never reaches UpSnap directly.
- **Shutdown commands** run as root *inside the container* (its own filesystem, no host
  mounts, no capabilities beyond `NET_RAW`, `no-new-privileges`). From there they can reach
  the LAN, which is their purpose (e.g. `sshpass … ssh host poweroff`). Only users granted
  the per-device *power* permission can trigger them. The Tips say so.
- No mounts outside the app folder, no host PID, no devices.

## Alternatives considered

- **Bridge network with routes only**: the UI works, but magic packets never reach the LAN,
  so the app could not wake anything — it would ship an app that cannot do its one job.
- **macvlan/ipvlan network**: needs the host's interface name and subnet, which differ on
  every box, and the host cannot reach a macvlan container without extra routes.
- **Directed broadcast through the bridge**: Linux does not forward directed broadcasts by
  default (`bc_forwarding`), and changing that is a host sysctl — a larger change than this.

## Data protection

All state (the PocketBase database with users, devices, permissions and settings, and its
log database) lives in `/app/pb_data`, mapped to `/DATA/AppData/upsnap/pb_data`, which is
archived on uninstall and restored with the app. The gate's sessions are in
`/DATA/AppData/upsnap/gate`.
