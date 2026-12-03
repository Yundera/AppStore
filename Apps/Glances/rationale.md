# Glances — rationale

`glances-backend` (the monitor itself) deviates from the defaults in two ways, both taken from
upstream's documented Docker deployment (`docker run -v /var/run/docker.sock:/var/run/docker.sock:ro
--pid host … nicolargo/glances`). The `glances` AppShield gate in front of it deviates in
nothing: stock sidecar, unprivileged, no host mount.

## Host PID namespace (`pid: host`) — permissions

Glances' process list, process count and per-process CPU/memory are read from `/proc`. In its
own PID namespace the container sees one process (Glances itself), so the processes panel —
half of the dashboard — would be empty and misleading. `pid: host` lets it see the server's
processes, which is what the app is for. This is the exact privilege the `permissions` item
names ("host network or PID namespace"); no other one is taken:

- **no** `privileged`, **no** `cap_add`, **no** host network namespace;
- `cap_drop: [ALL]`: the container keeps **no** Linux capability, so although it can see host
  processes it cannot signal them (`CAP_KILL` is dropped), trace them (`CAP_SYS_PTRACE` is not
  granted) or read another user's files (`CAP_DAC_OVERRIDE` is dropped). It reads only what
  `/proc` shows any unprivileged process (names, command lines, CPU and memory);
- `no-new-privileges:true`, so nothing in the container can regain a capability through a
  set-uid binary.

Process command lines can include arguments an operator would not want public, which is why
the dashboard is only reachable through the gate (below).

## Read-only Docker socket (`/var/run/docker.sock:ro`) — data-under-datadir, permissions (D3)

The containers plugin lists every container on the server with its status and its own CPU,
memory, network and disk I/O, through the Docker API. That is the only use of the socket.
The bind source is outside `/DATA`, so it is named here.

`:ro` makes the socket *file* read-only, not the Docker API: a process that can talk to the
socket can start a container, so code execution inside `glances-backend` would be equivalent
to host root. What bounds it:

- `glances-backend` is on the app-private `glances-internal` network only. It publishes no
  port, carries no proxy label and is no route's service; only the gate reaches it, and the
  gate forwards only to its port 61208;
- the gate requires the server's single sign-on (or the generated app password where there is
  none) for every path, the dashboard, its static files and its REST API (`/api/4/…`) alike;
- Glances only *reads* from the API (container list and stats); the web UI offers no action
  on containers.

The container runs as root (the image's default user, no `user:`): the socket is owned by
root, and dropping to `$PUID:$PGID` would need the host's `docker` group id, which differs
from box to box. Root here holds no capability (above) and touches no path under `/DATA`.

## Network, filesystem and IP plugins turned off

Without the host network namespace (not taken, see above) and without the host's filesystem,
Glances' `network`, `fs` and `ip` plugins would report only the container's own virtual
interface, its three bind-mounted files (`/etc/hosts`, …) and its private IP: figures that look
like the server's and are not. They are disabled with `--disable-plugin network,fs,ip`.
Per-container network traffic is still shown by the containers plugin, and disk I/O
(`diskio`) is read from `/proc/diskstats`, which is host-wide.

## No data volume (state-persistence)

Glances keeps no state: its configuration is the image's default `glances.conf` plus the
command-line options above, and its metrics are live, in memory only. There is nothing to
map under `/DATA/AppData/glances/` for the backend. The gate's sessions are persisted in
`/DATA/AppData/glances/gate`.
