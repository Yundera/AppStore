# BASED Pool Dashboard — rationale

## No host network for the scanner

The Umbrel listing runs `basedpooldashboard-scanner` (the image's `scanner.py`) with
`network_mode: host` so its automatic sweep sees the home LAN. That is a host-namespace
privilege the store treats as Critical, and on a PCS (often a cloud server with no LAN of
miners at all) it buys nothing. Here the scanner runs on the app's own bridge network with no
added privilege, capability or host namespace:

- **Adding a miner by its IP** (`/local/probe`, `/local/apply`) still works wherever the server can reach the
  miner: the bridge network's outbound NAT reaches LAN addresses, which is the path the scanner's
  own code allows a longer timeout for.
- **Scan network** (`/local/scan`) sweeps the /24 of the container's own address, so it
  normally finds nothing and says so. The description and Tips tell the user to add miners by IP.
  Checked on a demo PCS: `/local/scan` answered `{"devices": [], "subnet": "172.24.0.0/24"}`, and
  `/local/probe` reached out to the address given.

The scanner listens only on the app-internal network, and every endpoint requires
`SCANNER_TOKEN`, a per-app secret that only the dashboard's nginx holds and adds server-side.
The whole UI, including the Connect page that drives the scanner, is behind the AppShield gate.

## No data volume

`basedpooldashboard-web` is a static site served by nginx: it proxies the public BASED Pool API
and the scanner and stores nothing. The scanner stores nothing either, and the dashboard keeps
no browser storage. The only server-side state is the AppShield gate's sessions, mapped to
`/DATA/AppData/basedpooldashboard/gate`.

## Container user

Both image services run as the image's own unprivileged user (uid 101, the
`nginx-unprivileged` convention) and have no bind mount. The gate runs as 65534 on its declared
folder.

## Login

The dashboard has no login of its own (Umbrel puts its app proxy in front), so the AppShield
gate (`basedpooldashboard`) is the route's service and the only way in: platform SSO where the
box has it, the generated `APPSHIELD_PASSWORD` otherwise. The dashboard and the scanner are on
the app's own network only and publish no port.
