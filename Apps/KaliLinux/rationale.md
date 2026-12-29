# KaliLinux — rationale

## `cap_add: NET_ADMIN` on `kalilinux-backend` (`permissions`)

Kali installs `/usr/lib/nmap/nmap` with file capabilities
`cap_net_bind_service,cap_net_admin,cap_net_raw=eip`. The kernel refuses to `exec` a binary
whose permitted file capabilities are not all in the process's bounding set, and Docker's
default bounding set has `NET_RAW` and `NET_BIND_SERVICE` but not `NET_ADMIN`. Without it,
`nmap` fails for every user, root included:
`/usr/bin/nmap: exec: /usr/lib/nmap/nmap: Operation not permitted`. Nmap is the first tool of
a penetration-testing distribution, so the listing adds exactly this one capability.

Scope: the backend has no `privileged`, no host network and no host PID namespace, and sits
only on the app's private bridge network (`kalilinux-internal`) behind the AppShield gate.
`NET_ADMIN` therefore acts on the container's own network namespace (its interfaces, routes
and firewall rules), not on the server's. No other capability is added, and no device is
mapped.

## Root inside the container

The linuxserver.io image gives its desktop user (`abc`, running as `$PUID:$PGID`)
passwordless `sudo`, as upstream documents. That is root inside the container only, with the
capability set above; the only bind mount is the app's own folder
(`/DATA/AppData/kalilinux/config`, rule D1). The store description says so, and the listing
declares `audience: technical`.
