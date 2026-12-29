# MailFlow Rationale

## Authentication

MailFlow keeps its own login. On a box with single sign-on, it also signs people in through the box's
identity provider (MailFlow's native OIDC, with no gate in front: a gate would make everyone sign in
twice, and MailFlow already has its own sessions, 2FA and per-user accounts).

- **Box SSO.** The `x-compose-app.oidc` block asks Maison to register an OIDC client for this app. On
  every up, Maison writes `OIDC_ISSUER_URL`, `OIDC_CLIENT_ID` and `OIDC_CLIENT_SECRET` into the app's
  `.env`, and the `sso-config` step turns them into a MailFlow provider named "your server account"
  (slug `server`). The login page then shows **Sign in with your server account**. The provider is
  created with `provisioning_mode: open`, so anyone with an account on the box gets a MailFlow
  account on first sign-in, and with `admin_group_claim: groups` / `admin_group_value: admins`, so the
  box's admins are MailFlow admins and everyone else a regular user. MailFlow re-evaluates the group
  on each sign-in.
- **Password sign-up.** MailFlow's default makes the first account registered the admin. With box SSO
  that would let the first visitor take the install over before the owner signs in, so the compose sets
  `FIRST_USER_REGISTRATION` to `false` whenever `OIDC_CLIENT_ID` is set: sign-up starts closed, and
  further password accounts come only from an admin's invitation. Without SSO (plain CasaOS, or SSO
  turned off for the app before the first start) the variable is empty and the first account created
  becomes the admin, then sign-up closes (`auth-default`, onboarding case).

The callback is `/auth/oidc/server/callback`. MailFlow builds it from `APP_URL`, the app's primary
address. MailFlow has no back-channel logout, so none is declared.

### SSO settings written into MailFlow's database (`sso-config` step)

MailFlow has no environment variables for OIDC providers: they live in its `oidc_providers` table, which
Admin → Single sign-on edits, and the client secret is stored encrypted with `ENCRYPTION_KEY`
(`enc:v1:` AES-GCM). The `sso-config` step (`at: started`, `run: always`) therefore runs a short script
with `node` **inside the backend container**, importing MailFlow's own `db.js` and `encryption.js`, so
the row is written exactly as MailFlow writes it, never with a hand-made cipher. Values reach node with
`-e`, never spliced into the script.

- **Created once** with the box's defaults: name, scopes, provisioning mode and the admin group. An admin
  who changes those keeps the change.
- **Kept in step on every up**, because the box owns them: issuer, client id, client secret (a rotated
  secret lands on the next up) and `enabled`. The row is written only when one of them differs.
- **Without a client** (SSO turned off for the app, or a box without SSO), the provider is disabled only
  while it is still the box's client (its client id equals the one recorded in `.sso-client-id`), so a
  provider an admin configured by hand is left alone.
