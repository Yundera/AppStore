# HTPC Manager — Rationale

## The AppShield gate is the login

HTPC Manager starts with no login at all. Its optional username and password are rows in its
own SQLite database (`database.db`, settings `app_username` / `app_password`), with no
environment variable, config file or CLI switch to set them (the only switch, `--resetauth`,
clears them). Shipping it as is would leave the dashboard, and the API keys of every app it is
connected to, open to anyone who finds its address; seeding a login would mean writing into
the app's database.

So the listing puts an AppShield gate (`htpcmanager`) in front, as the only routed service:
the box's single sign-on, or the generated app password where there is none. HTPC Manager's
own login can stay empty; a user who also sets one in **Settings → General** simply gets a
second login behind the gate.

## The backend is also on the shared `pcs` network

`htpcmanager-app` is not routed and publishes no port. It sits on `htpcmanager-internal` (the
gate's link to it) **and** on `pcs`, because what HTPC Manager does is call the other apps of
the box — Sonarr, Radarr, SABnzbd, qBittorrent, Jellyfin… — by container name
(`sonarr:8989`). On the internal network alone it could not resolve or reach any of them, and
going through their public addresses would hit their own SSO gates. This is the same reason
CONTRIBUTING gives for a backend that sends mail through `smtp`: it needs the shared network to
reach a sibling, not to be reached.

The consequence: another container on the same PCS's `pcs` network could open
`htpcmanager-app:8085` without passing the gate. That path never leaves the host and is not
reachable from the internet; it is the same trust boundary `Apps/Prowlarr` documents for
`prowlarr-backend`. A user who wants that closed too can set HTPC Manager's own login under
**Settings → General**.

## Root init (D1)

`htpcmanager-app` has no `user:`: LinuxServer's s6 init runs as root to map `PUID`/`PGID` onto
its `abc` user and own `/config`, then starts HTPC Manager as `abc` (= `$PUID:$PGID`). It
touches only its own app folder (`/DATA/AppData/htpcmanager/config`). No `privileged`, no
`cap_add`, no device, no host network.

## Data

Everything HTPC Manager keeps — `database.db` (all settings, the connected apps and their API
keys), logs and its cache — is under `/config`, mapped to `/DATA/AppData/htpcmanager/config`.
The gate's sessions are in `/DATA/AppData/htpcmanager/gate`.
