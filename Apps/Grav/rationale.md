# Grav — Rationale

## What exception is requested

The website Grav serves is public: its pages at `https://grav-<domain>/` are readable without
signing in. Only the admin panel, `/admin`, which the tile opens, requires a login.

## Why it is necessary

Grav is a website builder. Publishing pages that visitors can read is the whole point of the
app, so a login in front of the site would defeat it, as it would for WordPress or any other
CMS.

## Mitigations

- The admin panel, where pages, users, plugins and configuration are changed, requires the
  `admin` account. That account is created at install with a generated password (Grav Login
  plugin CLI, `bin/plugin login new-user`) and shown in Maison's Credentials dialog, so the
  "create the first administrator" page is never left open to the first visitor.
- Grav has no public sign-up: the Login plugin's registration is off by default, and the
  listing does not turn it on.
- Pages are only visible once published; the description and tips tell the owner the site
  is public.

## Alternatives considered

- AppShield in front of the whole app: the site would be readable only by the box's own
  users, which is not a website.
- AppShield in front of `/admin` only (an in-app router): Grav's own admin login already
  protects it, with a generated credential, so a second gate would add a service and a
  second sign-in for no gain.

## Data protection

Everything Grav keeps (pages, media, accounts, configuration, plugins, themes, backups) is
under `/DATA/AppData/grav/config`. The container runs LinuxServer's s6 init as root and Grav
as `PUID:PGID`, touching only its own app folder.
