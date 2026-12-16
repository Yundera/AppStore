# Wireshark — rationale

## `cap_add: NET_ADMIN` on `wireshark-backend` (`permissions`)

The linuxserver.io image installs `/usr/bin/dumpcap`, Wireshark's capture engine, with file
capabilities `cap_net_raw,cap_net_admin=eip` (`setcap` in its Dockerfile), so that the desktop
user can capture without root. The kernel refuses to `exec` a binary whose permitted file
capabilities are not all in the process's bounding set, and Docker's default bounding set has
`NET_RAW` but not `NET_ADMIN`. Without it, dumpcap cannot start for any user and Wireshark can
list or capture on no interface at all, including its remote (SSH) capture sources. Upstream
documents `NET_ADMIN` as required for packet capture, so the listing adds exactly this one
capability.

Scope: the backend has no `privileged`, no host network and no host PID namespace, maps no
device, and sits only on the app's private bridge network (`wireshark-internal`) behind the
AppShield gate. `NET_ADMIN` therefore acts on the container's own network namespace (its
interfaces, routes and firewall rules), not on the server's, and Wireshark sees only the
app's own traffic there. Upstream's suggested host networking is deliberately not used: it
would expose the server's traffic and the desktop's port outside the gate. No other
capability is added.

The only bind mount is the app's own folder (`/DATA/AppData/wireshark/config`, rule D1).
