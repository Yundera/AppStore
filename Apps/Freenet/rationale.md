# Freenet — Rationale

Two things to know when reviewing: some paths skip the login, and the node updates itself.
The rest follows the store's rules.

## Static files of Freenet web apps skip the login

**What:** `freenet-router` sends every request to the AppShield gate except a `GET` or `HEAD`
for a file below `/v1/contract/web/<contract>/`, which goes straight to the node, without its
cookies or `Authorization` header.

**Why it is necessary:** Freenet runs each web app in a sandboxed frame with an opaque origin.
Browsers load that frame's scripts, styles and fonts without cookies, so a login in front of
them refuses them and the app is a blank page. Freenet documents this limit
([client API exposure](https://github.com/freenet/freenet-core/blob/main/docs/client-api-exposure.md)),
and we saw it with AppShield alone.

**What stays behind the login:** the dashboard, every app's own page (it carries the node's
session token), the frame itself, every websocket, every other method and every other path. The
websocket is the only way to read or change the node's data. Paths that are relative or
encoded (`..`, `%2e`, `%2f`, `%5c`, `%25`, `//`) always go to the gate.

**What is exposed:** the published files of a Freenet app, which any Freenet node already
serves. Someone who knows an app's address could use this server to download its files, and so
learn that the server runs Freenet.

**Alternatives considered:**
- `ALLOWED_PATHS` on the gate: also opens the app pages, so a signed-out visitor gets a broken
  app instead of the login.
- No login: the node's API has none, and gives full control of the node.
- Freenet's hosted mode: meant for many visitors with tokens of their own, and not behind a login.

## The node updates itself

**What:** the image is pinned, but the node installs newer releases into
`/DATA/AppData/freenet/data/bin` and runs those.

**Why it is necessary:** Freenet releases several times a week, and peers refuse a node older
than the network's minimum version. With updates off, the app would stop working until the store
caught up. The updater checks each release's signature.

**Consequence:** the version on the dashboard can be newer than the store's. The newer of the
image's and the data folder's binary always runs, so a store update never downgrades it.

## Other choices

- **`freenet-loopback`:** the node gives full function only to clients on `127.0.0.1`. This
  nginx holds the network namespace the node runs in and connects from there. Its port 8080 has
  no login, so it is on the app's internal network only.
- **Root image:** the entrypoint starts as root to set ownership of its data folder, then runs
  the node as uid 1000. It mounts only the app's own folder.
- **Peer port:** optional. Without a public address the node connects by hole punching.
