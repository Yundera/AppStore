# CyberChef — rationale

## No data volume

`cyberchef-backend` (`ghcr.io/gchq/cyberchef`) is a static single-page application served by
nginx. Every operation runs in the browser (in web workers); the server stores nothing and
receives none of the data a user pastes. What a user would expect to persist — saved
recipes, options, the theme — is kept in the browser's `localStorage`, on the user's device,
not in the container. There is therefore no state location to map, and no folder under
`/DATA/AppData/cyberchef/` is needed.

## Container user

`cyberchef-backend` runs as the image's own unprivileged user (uid 101, the
`nginx-unprivileged` convention) and touches no host path at all: it has no bind mount. No
privilege, capability or host namespace is added.

## Login

CyberChef has no login of its own, so the AppShield gate (`cyberchef`) is the route's
service and the only way in: platform SSO where the box has it, the generated
`APPSHIELD_PASSWORD` otherwise. The backend is on the app's own network only and publishes
no port. The app has no PWA manifest or other credential-less first-party request, so the
gate needs no `ALLOWED_PATHS` and no router in front of it.
