# Scrutiny — Rationale

## What deviation is requested

Two deviations, both in `scrutiny-backend` (the omnibus Scrutiny container). The
`scrutiny` AppShield gate in front of it deviates in nothing: stock sidecar, no
capabilities, no host mounts.

1. **`privileged: true`**, with the container running as root (the image's default
   user; no `user:` is set).
2. **One bind mount outside `/DATA`**: `/run/udev:/run/udev:ro`, read-only.

Its two writable mounts, `config/` and `influxdb/`, are ordinary binds under
`${DATA_ROOT:-/DATA}/AppData/scrutiny/`. Nothing under `/DATA/Documents`, `Downloads`,
`Media`, `Gallery` or any other app's folder is mounted.

## Why it is necessary

Scrutiny is a disk-health monitor: its collector runs `smartctl` against every block
device of the host and stores the S.M.A.R.T. attributes. That means:

- **Device access.** `smartctl` opens each disk node (`/dev/sdX`, `/dev/nvmeX`, `/dev/vdX`)
  and issues ATA/SCSI pass-through (`SG_IO`) and NVMe admin commands. A container sees
  host disks only if they are passed in. Upstream's compose lists them one by one
  (`devices: [/dev/sda, /dev/sdb]` plus `cap_add: SYS_RAWIO`), but a store listing
  cannot know a box's disk names: a `devices:` entry that does not exist on the host makes
  `docker compose up` fail, so a list written for one box breaks the install on another
  (a VM with `vda`, an NVMe-only box, a box with three disks). `privileged: true` is the
  one setting that exposes exactly the disks the host has, whatever they are called, and
  also grants the `CAP_SYS_RAWIO` (ATA/SCSI pass-through) and `CAP_SYS_ADMIN` (NVMe admin
  commands) that `smartctl` needs on them.
- **Root.** The disk nodes are owned by `root:disk` and pass-through ioctls are refused
  to a non-root user even with the device present; the image runs its collector, its web
  server and InfluxDB as root under s6.
- **`/run/udev` (read-only).** `smartctl --scan` and the collector use udev's database to
  read stable identifiers (WWN, serial) for each device, so a disk keeps its history when
  its `/dev` name changes between boots. This is the mount upstream documents. It is
  mounted `:ro`; nothing is written there.

## Security mitigations in place

- **Login on by default.** Scrutiny has no authentication of its own; the backend is
  reachable only through the AppShield gate (platform SSO, or a generated per-app
  password where the box has no SSO). It publishes no port, carries no proxy label, and
  is on the app-private `scrutiny-internal` network only.
- **InfluxDB is not exposed.** Upstream's example publishes 8086 (the InfluxDB admin UI);
  this listing publishes nothing, and InfluxDB's token and initial admin password are
  generated per install (`x-compose-app.secrets`) instead of upstream's built-in defaults.
- **No access to user data.** The only writable mounts are the app's own folder; the one
  host mount is read-only udev metadata.
- **Resource limits**: `memory: 1G` on the backend, `128M` on the gate.

The residual risk is real and is the reason for `audience: technical`: a privileged
container can reach every host device, so code execution inside `scrutiny-backend` is
equivalent to root on the host. What bounds it is that nothing reaches the backend except
the SSO-gated sidecar.

## Alternatives considered and rejected

- **Enumerate `devices:` + `cap_add: [SYS_RAWIO, SYS_ADMIN]`** (upstream's shape). Narrower,
  but host-specific: it fails to start on any box whose disks are named differently,
  and silently ignores disks added later. Not usable in a store listing.
- **Mount `/dev` + capabilities + `device_cgroup_rules`.** Approximates `privileged`
  with more moving parts and still needs the device cgroup opened to every block
  device; it is no smaller in practice and is not what upstream supports.
- **Hub/spoke mode (collector on the host).** Needs installing a binary and a cron job on
  the host, which a store listing cannot do.

## Data protection

Scrutiny stores only telemetry about the disks: `config/scrutiny.db` (devices and
settings) and `influxdb/` (S.M.A.R.T. history). Both are under the app folder, so they
are archived on uninstall and come back with a restore.
