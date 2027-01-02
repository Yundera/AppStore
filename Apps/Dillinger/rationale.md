# Dillinger — rationale

## A router that answers one path itself (`/theme-github.js`)

Dillinger 3.39.1 sets its editor theme with `setTheme("ace/theme/github")`
(`public/js/base/base.controller.js`), but its bundle does not include that theme. Ace
then loads it as a script from `/theme-github.js`, which the server does not have. Every
page load gets a 404, and the browser logs a console error (wrong MIME type). The editor
falls back to Ace's built-in default theme (textmate). The same happens with the image
run on its own. It is upstream behaviour, not something the listing causes.

`dillinger-router` (nginx, behind the AppShield gate, on the app's own network only)
proxies every request to Dillinger unchanged, except that one exact path. It answers that
path with a one-line Ace module that defines `ace/theme/github` as the built-in textmate
theme. The editor therefore looks exactly as it did before, and the 404 and console error
are gone. This needs no change to application code or image, and the response is fixed text, so no
other path can reach it.

## Dillinger's export code is corrected at start (PDF export crash)

Two bugs in Dillinger 3.39.1's `plugins/core/server.js` raise an error that nothing catches.
Node then exits, and every request is a 502 for a few seconds while the server restarts:

1. **Every PDF.** `fetchPdf` sends the PDF with `res.send(content)`, then calls
   `res.end('The PDF file was sent')` on the finished response
   (`ERR_STREAM_WRITE_AFTER_END`).
2. **Preview as > PDF with a title outside Latin-1** (Chinese, Cyrillic, ...). The title is
   written unencoded into the `Content-Disposition` header, which Node refuses. The HTML and
   Markdown previews have the same line and answer 500.

3.39.1 is the last release LinuxServer packaged, so there is no fixed image to move to. The
listing mounts a short script in `/custom-cont-init.d`, the folder LinuxServer images provide
for start-up customisation. Before Dillinger starts, it edits the container's copy of that
file: it deletes the redundant `res.end(...)` line and encodes the title in the header
(`filename*=UTF-8''...`). The PDF itself is unchanged, because `res.send` already sends it in
full. The script matches those exact lines only, so it changes nothing on a restart or on a
build that no longer has them, and it touches no user data.

## Documents are kept in the browser

Dillinger stores documents in the browser's local storage, not on the server (LinuxServer's
image docs: "storage for this application is in your browser session not server side. Only
plugin configurations will ever be stored server side"). The only server-side state is the
plugin configuration under `/config/configs`, which is mapped to
`/DATA/AppData/dillinger/config`. The description and tips say where documents are kept.

## Deprecated image

LinuxServer.io deprecated `linuxserver/dillinger` on 2024-03-20, and `v3.39.1-ls196` is its
last build (amd64 + arm64). Upstream Dillinger's latest release is also 3.39.1. The listing
says so in its description. The app's only exposure is behind the AppShield gate.

## Chromium runs without its own sandbox (`CHROMIUM_USER_FLAGS: "--no-sandbox"`)

**Export as > PDF** renders the document in Chromium through Puppeteer, inside the backend
container. Chromium's sandbox has to create user and PID namespaces, and Docker's default
seccomp profile refuses that, so as shipped by LinuxServer every PDF export fails with
"Failed to launch the browser process! Failed to move to new namespace … Operation not
permitted". The usual alternatives would give the container real privileges
(`seccomp=unconfined`, `cap_add: SYS_ADMIN`, `privileged`). Instead the listing sets
`CHROMIUM_USER_FLAGS`, which Alpine's `/usr/bin/chromium-browser` wrapper appends to
Chromium's command line, and so turns off Chromium's internal sandbox only. The container
keeps Docker's default seccomp profile and capabilities, and runs no `cap_add` or
`privileged`. Chromium only ever renders the signed-in user's own document, in a container
that is reachable only through the AppShield gate.
