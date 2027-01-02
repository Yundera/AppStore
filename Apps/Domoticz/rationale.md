# Domoticz — rationale

## Domoticz's own login is off (`-nowwwpwd`); the AppShield gate is the login

Domoticz 2023.2 creates a default admin user `admin` with the well-known upstream default
password on a fresh database, and offers no environment variable, config key or CLI switch to
set a different one. Shipping that login as the app's only protection would be a default
password on a reachable service.

So the listing puts an AppShield gate (`domoticz`) in front and
starts Domoticz with its documented `-nowwwpwd` switch (passed through LinuxServer's `WEBROOT`
variable, whose words the image's run script appends to the command line). Domoticz then trusts
its clients instead of asking for a second login. That is safe here because `domoticz-app` is
only on the app's own network (`domoticz-internal`), publishes no port, and is reached only
through the gate (apart from the one static file below). Domoticz logs a "SECURITY RISK" line at every start because of the switch;
that line is expected.

## `/manifest.json` is served outside the gate, by the app's own router

Browsers fetch a page's `<link rel="manifest">` without cookies, so the gate answers with a
redirect to the login host, which the browser blocks as cross-origin: a console error on first
load. `/manifest.json` is static metadata (app name, colours, icon paths) and says nothing about
the user or the devices.

`domoticz-router` (nginx, in front of the gate, as in `Apps/Dashdot` and `Apps/BentoPDF`) has one
exact-match `location = /manifest.json` with a fixed upstream URI. nginx normalises the path
before matching, so `/manifest.json/../json.htm` goes through the gate like every other path. The
gate's `ALLOWED_PATHS` is not used, because it matches raw prefixes.

## Root init (D1)

`domoticz-app` has no `user:`: LinuxServer's init runs as root, then drops to `$PUID:$PGID`
(user `abc`) for Domoticz. It touches only its own app folder (`/DATA/AppData/domoticz/config`).

## Deprecated image

LinuxServer.io marked `linuxserver/domoticz` deprecated on 2023-11-29; `2023.2-ls143` is its
final build (amd64 and arm64, the same digest as `latest`). The description says so.
