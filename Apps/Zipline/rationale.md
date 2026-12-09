# Zipline — rationale

## Public share links (`auth-default`, `auth-gate`)

Zipline's web UI is behind its own mandatory login. The first visit creates the administrator
account (first-visit onboarding); after that every page of the dashboard requires signing in,
and public registration is off by default (`featuresUserRegistration` defaults to `false`).

The links Zipline produces for sharing — `/u/<file>`, `/raw/<file>`, `/view/<file>` and
`/go/<code>` short URLs — are deliberately reachable without an account: handing a link to
someone who has no account is the purpose of the app. A file can still be restricted with a
password, a view limit or an expiry date. Nothing else is public.

## Root container (`permissions`, rule D1)

The upstream image has no `USER` and runs as root. It touches only its own app folder
(`/DATA/AppData/zipline/uploads`, `public`, `themes`); no user folder is mounted.