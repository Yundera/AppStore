# OpenVPN Access Server — Rationale

## What deviation is being requested

The `openvpn` service runs as **root** (the image has no `user:`; no override is set) and adds
one Linux capability, **`NET_ADMIN`**. It sets one container-scoped sysctl,
`net.ipv4.ip_forward=1`, and publishes **UDP 1194** with `ports:`.

## Why it is necessary

- **`NET_ADMIN`**: Access Server's OpenVPN daemons create `tun` interfaces, assign addresses,
  install routes and program the iptables NAT rules that let VPN clients reach the internet
  and the home network. Without it the web UI starts but no tunnel can be established. The
  image's entrypoint also creates `/dev/net/tun` with `mknod`, which Docker's default
  capability set already allows; nothing else is added. (The CasaOS reference listing runs
  the container `privileged: true`; that is not needed and is not used here.)
- **Root**: the image's entrypoint and `openvpnas` supervisor run as root by design (they
  manage interfaces and drop privileges for the daemons themselves). The only bind mount is
  the app's own folder, `${DATA_ROOT:-/DATA}/AppData/openvpn/data` → `/openvpn`.
- **`net.ipv4.ip_forward=1`**: required to route VPN clients' traffic; it applies inside the
  container's own network namespace only (no host networking), so the host is not changed.
- **UDP 1194**: the OpenVPN protocol is not HTTP and cannot go through the platform's web
  proxy; VPN clients dial it directly. The app declares `requires: [public-ip]` (and the
  `needs-public-ip` tag) so it is hidden on a box that cannot accept inbound connections. The
  web UI (943) is only `expose:`d and reached through the platform router.

## Mitigations

- The Admin and Client web UIs require Access Server's own login. The `openvpn` admin's
  password is a per-app generated secret, set with Access Server's CLI
  (`sacli SetLocalPassword`) and shown in Maison's Credentials dialog.
- No user folder (`/DATA/Documents`, `/DATA/Media`, …) and no host path is mounted.
- Memory is capped at 1 GiB and CPU weight at 50.
