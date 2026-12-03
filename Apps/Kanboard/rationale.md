# Kanboard — Rationale

## What exception is requested

- The `kanboard` service has no `user:` and starts as root (the official image's own entrypoint).
- Its data and plugins folders, and the `admin-password` setup step, use the image's `nginx`
  user (`100:101`) rather than `$PUID:$PGID`.

## Why it is necessary

**Root entrypoint:** the official `kanboard/kanboard` image runs nginx, php-fpm and crond under
s6. Its entrypoint (`/usr/local/bin/entrypoint.sh`) runs as root to generate a self-signed cert
in `/etc/nginx/ssl` and to `chown -R nginx:nginx` `/var/www/app/data` and `/var/www/app/plugins`
on every start; php-fpm (`user = nginx` in `php-fpm.conf`) and nginx then serve as `nginx`.
With `user: $PUID:$PGID` the entrypoint cannot do that work, nginx cannot bind port 80, and
php-fpm cannot switch to `nginx`.

**`nginx` instead of `$PUID:$PGID`:** the entrypoint re-owns both folders to `nginx` on every
start, whatever owner they had, so that is the only owner that holds. `folders` declares the
same owner so the two never fight: Maison re-owns a declared folder before every `up`, and with
`$PUID` a running container that `up` leaves alone would lose write access to its own database
directory (SQLite writes its journal next to the database). The setup step writes `data/` as
that same user, so every file it creates already has the owner the app expects.

**The setup step:** Kanboard creates its SQLite database on first use with the well-known
account `admin` / `admin`. The step creates the database *before* the web server first starts
and sets the administrator password with Kanboard's documented CLI
(`cli user:reset-password admin`), so the default login never exists on a running server.

## Mitigations

- Everything binds only into `/DATA/AppData/kanboard/` (`data/`, `plugins/`). No user folder,
  no Docker socket, no extra capabilities, no host network, no published port.
- The web server and PHP run as `nginx`, not root.
- The setup step runs as `nginx` with `--network none`, only on a fresh install (guarded on
  `data/db.sqlite`), and only touches `data/`.
- Memory limit 256M on the service.

## Alternatives considered

- **A `started` step once the app is up:** leaves `admin` / `admin` live on the network
  between the first request and the step, and has to wait for the app.
- **Writing the password hash into the database:** not how Kanboard documents it; the CLI is.
- **AppShield in front:** Kanboard's own login is mandatory and has no self-registration, so a
  second gate adds nothing.

## Data protection

All state (SQLite database with projects, tasks, users, settings and sessions; attachments;
plugins) lives under `/DATA/AppData/kanboard/` and survives uninstall/reinstall. The setup step
never touches an existing database. Login: private as shipped. The only account is `admin`
with a generated password (`KANBOARD_ADMIN_PASSWORD`, shown under Credentials, changeable from
Maison through the same CLI); Kanboard has no self-registration (new users are created by an
administrator or invited by one).
