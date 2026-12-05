# LobeChat — rationale

## No data volume

`lobechat-app` (`lobehub/lobe-chat`) is the browser-database edition of LobeChat: a Next.js
server that serves the web UI and relays chat requests to the AI provider the user configured.
It stores nothing on the server: conversations, assistants, settings and provider API keys are
kept in the browser's IndexedDB, on the user's device (LobeChat's **Settings > Data Storage**
shows the browser storage in use and offers Import / Export). The image declares no volume and
the listing sets no server-side key or database, so there is no state location to map and no
folder under `/DATA/AppData/lobechat/` besides the gate's own. The description and tips tell the
user that their data lives in their browser.

The server-database edition (`lobehub/lobe-chat-database`, PostgreSQL plus S3 storage and its
own auth provider) is a different image and is not what this listing ships.

## Container user

`lobechat-app` runs as the image's default user and touches no host path at all: it has no bind
mount (rule D1). No privilege, capability or host namespace is added.

## Login

The whole app, UI and `/webapi` / `/trpc` endpoints alike, is behind the AppShield gate, so
LobeChat's own `ACCESS_CODE` is not set: the gate is the login, and no provider key is held on
the server for anyone to use.
