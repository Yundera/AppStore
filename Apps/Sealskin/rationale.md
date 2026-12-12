# SealSkin — Rationale

## What exception is requested

1. **The Docker socket** (`/var/run/docker.sock`) is bind-mounted into `sealskin`. That is a
   bind source outside `/DATA/AppData/sealskin/` (`data-under-datadir`), and in effect it gives
   full control of the host's Docker daemon.
2. **Root init** (`permissions`, rule D3). The `sealskin` service has no `user:`.
   LinuxServer's s6 init starts as root for four things: mapping `PUID`/`PGID` onto its `abc`
   user, adding `abc` to the group that owns the Docker socket (its gid differs between hosts),
   generating the proxy certificate and server key in `/config/ssl`, and owning `/config` and
   `/storage`. After that it runs the server as `abc` (`s6-setuidgid abc sealskin-server`), and
   the server starts every session container as `PUID:PGID` as well. The only thing outside
   `/DATA/AppData/sealskin` that the service touches is the socket above.

There is no `privileged`, no `cap_add`, no host network or PID namespace, and no published port.

## Why it is necessary

SealSkin streams desktop applications, and each session is a container that the server starts,
stops and removes through the Docker Engine API. It also pulls the application images an
administrator installs from SealSkin's own App Store. Without the socket, nothing can be
launched. Upstream documents the socket as required ("Every session is a container the server
starts through it").

The server finds its own container by the name `sealskin` and learns three things from it: the
host paths behind `/config` and `/storage` (which it bind-mounts into sessions as users' home
directories), and the network to put sessions on. That is why `container_name` is `sealskin`
and must stay so.

## What the app does through the socket

- It pulls the images of the applications an administrator installs in SealSkin (by default
  from LinuxServer's `sealskin-apps` registry) and runs them as session containers named after
  the session, on the app's own network `sealskin-net`, as `PUID:PGID`, with the user's home
  directory from `/DATA/AppData/sealskin/storage` mounted.
- It does not manage other containers. The socket would technically let it act on them.

## Mitigations

- **A login is on as shipped.** The web app signs in with the root key of the built-in
  administrator `admin`. The key is generated per install (`SEALSKIN_ROOT_KEY`, under
  `x-compose-app.secrets`) and passed through SealSkin's documented `SEALSKIN_ROOT_KEY`
  setting. It is shown in the tile's Credentials dialog, and no `/config/root_key` file is
  written. SealSkin has no self sign-up: on the web, the root key and a configured identity
  provider are the only ways in (sign-ins that a provider creates are held for approval by
  default). The API answers 401 without a sign-in, and five wrong keys from one address within
  a minute close the form.
- **Sessions are kept off the shared network.** SealSkin puts sessions on the network its own
  container is on, and a session runs arbitrary web content. So the server is only on the
  app's own network (`sealskin-net`), and a small nginx router (`sealskin-router`) is the only
  service on the shared network. The router re-encrypts to SealSkin's self-signed HTTPS session
  port 8443. It adds no path rules.
- Nothing is published. 8000 (the Chrome extension's plain-HTTP fallback for a self-signed
  certificate) and 8444 (the cluster peer listener) are not used. The platform's certificate is
  trusted, so the extension, mobile apps and web app all use HTTPS through the route.
- The listing is `audience: technical`, and the description says before install that the app
  holds the Docker socket.

## Session isolation is off

`SEALSKIN_SESSION_ISOLATION` is set to `false`. With isolation on, each session opens on its
own host, `<session id>.<session domain>`. That needs wildcard DNS and a wildcard certificate
that the platform does not route to an app, so every web session would fail to open. With
isolation off, sessions open at `/<session id>/` on the app's own address. SealSkin serves the
session's web client from the application image there. This trusts the publisher of each
installed application image (by default LinuxServer) with the viewer's web sign-in, as upstream
documents for this mode.

## Known limits

- Session containers are started by SealSkin, not by this dashboard. They do not appear as
  apps, and they keep running while SealSkin is stopped. The tips tell the user to stop
  sessions in SealSkin before stopping or uninstalling it.
- Behind the router, SealSkin sees every browser as coming from the router's address. It trusts
  no proxy, because none has a fixed address. The root-key lockout (five wrong keys a minute)
  therefore counts all visitors together.

## Data protection

All state is in `/DATA/AppData/sealskin`:

- `config/` holds the keys and certificate, users, groups, installed applications, templates,
  web sign-ins and cluster records.
- `storage/` holds users' home directories, uploads and shared files.

Both are in the app's archive on uninstall. A live uninstall and restore kept the installed
applications and the administrator's sign-in. The app mounts no user folders.
