# Maybe Finance — rationale

## The PWA manifest and its icon are served outside the gate, by the app's own router

Maybe's self-hosted sign-up stays open to anyone who reaches it unless the admin turns on
*Require invite code for signup* (off by default), so the whole app sits behind the AppShield
SSO gate (`maybefinance`), and the Rails backend (`maybefinance-web`) is on the app-private
network only. Two static paths are the exception:

- Every Maybe page links `<link rel="manifest" href="/manifest">` with no `crossorigin`
  attribute, so browsers fetch it **without credentials** and the SSO cookie never reaches the
  gate. The gate answered with a redirect to the login host, and the browser logged a CORS
  error on every page load.
- `/manifest` is Rails' built-in PWA controller rendering Maybe's static
  `app/views/pwa/manifest.json.erb` (name "Maybe", colours, start URL `/`, one icon), identical
  for every visitor and reached without a Maybe session. It carries nothing about the user or
  their data. `/logo-pwa.png` is the one icon it names, a static file of the image.
- The gate carries **no** `ALLOWED_PATHS` (AppShield matches an exempt path as a raw prefix
  and forwards it un-normalised). Instead `maybefinance-router` (nginx, in front of the gate,
  as in `Apps/KiwixServer`) has one exact-match `location` per path, GET only, proxied to the
  backend with that fixed URI. nginx resolves dot segments and percent-escapes before
  matching, so a path such as `/manifest/../accounts` normalises to `/accounts` and goes to
  the gate like every other path. Neither is a machine-client path, so `OAUTH_RESOURCE` does
  not apply.
