# Files (root): rationale

## What deviates

In `filesroot-backend`:

1. It mounts the **host's whole filesystem** (`/`) read-write.
2. It runs as **root** (`user: 0:0`).
3. It has **no login of its own**.

## Why

**It is the app.** `Files` already covers `/DATA`. This is the administrator's variant,
for what lies outside it: a file in `/etc`, a log in `/var/log`, something in `/root`.
Without the host mount or without root it would do nothing `Files` does not.

**Instead of FileBrowser (root).** FileBrowser's upstream was archived on 2026-09-01, so
it gets no more security fixes. Its share links also need three paths left open in front
of the sign-in gate, on an app that is root over the server. Files is maintained by
Yundera and has no share links, so only `api/health` is open.

**No login of its own**, for the same reason as `Files`: the AppShield gate is the login.

## What limits it

- **The gate is the only way in.** `filesroot-backend` is alone with the gate on
  `filesroot-internal`. It is not on `pcs`, has no route and publishes no port, so no
  other app can reach it.
- **Five capabilities** (`CHOWN`, `FOWNER`, `FSETID`, `DAC_OVERRIDE`,
  `DAC_READ_SEARCH`), `no-new-privileges`, a read-only container filesystem. These limit
  what a bug could do to the kernel or the network. They do not protect the host's
  files: writing those is what the app is for, and whoever can write them all can take
  over the server.
- **System folders are protected as a whole.** The app refuses to move, rename or
  delete `/etc`, `/usr`, `/var` and the other top-level system folders, and the data
  folder. What is inside them can be changed.
- **`/proc`, `/sys` and `/dev` are not reachable** through the app.
- **Sockets, pipes and devices are not opened**, so it is no path to Docker's API.
- **Files keep working for their owners.** An edited file keeps its owner and mode. A
  new one takes them from its folder, so nothing root-owned appears in the user's
  folders or in an app's.
- **Delete goes to a trash**, kept 30 days in `/DATA/AppData/filesroot/state`. That
  folder is root-only (`0700`), because the trash can hold files only root may read.

## Accepted risk

The owner can break the server with it: a wrong change in `/etc` or `/boot` can stop it
from starting. The title, tagline, description and tips say so before the install, and
`audience: technical` hides the app until the owner turns on *Show technical apps*.

## Rejected

- **Extending `Files`.** Every server that has it would silently get a root tool.
- **Mounting `/` read-only.** Repairing a file is the main reason to install it.
- **A non-recursive mount**, as `QDirStatRoot` uses. Other disks would show as empty
  folders. What it keeps out there (sockets, `/proc`) the app refuses here.
