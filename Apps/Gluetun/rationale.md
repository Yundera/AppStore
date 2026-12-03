# Gluetun — Rationale

## What exception is requested

Three linked deviations, all on the single `gluetun` service:

1. **Runs as root** (the image's default user; no `user:`).
2. **`cap_add: [NET_ADMIN]`** — one extra Linux capability on top of Docker's default set.
3. **`devices: [/dev/net/tun]`** — the kernel TUN device node, a host path outside `/DATA`.

No `privileged: true`, no host network, no host PID namespace, no other capability.

## Why it is necessary

- **`NET_ADMIN` + root** — Gluetun's whole job is to build a VPN tunnel and a kill-switch
  firewall: it creates the `tun0` interface, replaces the container's default route with the
  tunnel, and programs `iptables` so that nothing leaves except through the tunnel. Each of
  those needs `CAP_NET_ADMIN`, and the upstream image runs as root for it
  ([Gluetun wiki](https://github.com/qdm12/gluetun-wiki), every documented compose example).
- **`/dev/net/tun`** — OpenVPN and kernel WireGuard open the tunnel through this device. It
  is the upstream-documented device mapping.

All of this happens inside the **container's own network namespace**: the capability lets
Gluetun change the routes and firewall of its own container, not those of the host.

## Mitigations

- **Nothing is published.** The compose has no `ports:`. The HTTP proxy (`8888`) and the
  Shadowsocks proxy (`8388`) are only `expose`d on the box's shared network, for other apps.
- **Both proxies require a password**, each its own generated secret
  (`GLUETUN_HTTPPROXY_PASSWORD`, `GLUETUN_SHADOWSOCKS_PASSWORD`), shown in the tile's
  Credentials dialog. No credential is written in the listing.
- **The control API is bound to `127.0.0.1:8000`** inside the container, so nothing outside
  the container can query or change the VPN.
- **Kill switch:** Gluetun's firewall drops all outbound traffic that is not going through
  the tunnel, so a dropped VPN never leaks the box's real address through the proxies.
- **Idle until configured:** with no VPN provider entered, the container does not start
  the VPN at all — it idles and logs what is missing, instead of crash-looping.
- The image is the upstream official one, pinned (`qmcgaw/gluetun:v3.41.3`); 256M memory
  limit; `cpu_shares: 50`.

## Alternatives considered

1. **`user: $PUID:$PGID`** — rejected: a non-root process cannot create the tunnel
   interface or program the firewall; Gluetun exits at startup.
2. **No `/dev/net/tun` mapping** — Gluetun can sometimes create the node itself, but that
   depends on the host's device cgroup policy; the upstream-documented mapping is the
   reliable form.
3. **Userspace WireGuard / no capability** — not supported by Gluetun: its kill switch is an
   `iptables` firewall and always needs `NET_ADMIN`.
4. **Publishing the proxies on the host** — rejected: they would be open to the internet and
   to the LAN. Apps on the box reach them over the shared network, which is what they are for.

## Data protection

- The only bind mount is `/DATA/AppData/gluetun/data` → `/gluetun`: the refreshed VPN server
  list (`servers.json`), any custom OpenVPN/WireGuard configuration the user drops there, and
  the control-server auth file. No user folder (`/DATA/Documents`, `Downloads`, `Media`,
  `Gallery`) is mounted; Gluetun reads no user data.
- The VPN credentials the user enters at install are stored in the app's own `.env` on the
  box, never in the store entry.
