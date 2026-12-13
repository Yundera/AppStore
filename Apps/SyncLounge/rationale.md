# SyncLounge — rationale

## No server-side state

SyncLounge keeps nothing on the server that must survive a reinstall. Its rooms, members and
chat live in the sync server's memory for as long as a room is in use, and end when it is
empty. A user's Plex sign-in, chosen server and player, and their settings are kept in the
browser's local storage, not on the server. The image (LinuxServer's) declares no volume.

The backend's `/config` is still mapped into the app folder, as for every LinuxServer
image, so anything the image writes there is kept. Nothing else in the container is state.

## Login

SyncLounge has no login of its own. The AppShield gate in front of it is the login
(`auth-default`); SyncLounge then asks each user to sign in with plex.tv, declared under
`x-compose-app.accounts`.
