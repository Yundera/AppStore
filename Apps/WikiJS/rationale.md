# Wiki.js — rationale

## Why an AppShield gate, and not only Wiki.js's own login

Wiki.js 2 has its own accounts, and its setup page creates the administrator on first open.
But its built-in **Guests** group is granted `read:pages`, `read:assets` and `read:comments`
on every path by default, so a fresh wiki shows its pages to anyone who opens the address
without signing in. The listing therefore puts the AppShield SSO gate in front of the whole
wiki (`auth-default`, `auth-gate`). Wiki.js's own login and permissions still apply inside.

## The one path that does not go through the gate

`wikijs-router` (nginx) is the route's service and sends every request to the gate, except
exactly `/_assets/manifest.json`, which it serves from the backend
(`location = /_assets/manifest.json`, with a fixed upstream URI).

- **Why:** browsers fetch a page's web-app manifest **without cookies**. Through the gate it
  would be redirected to the SSO login on another origin, and the browser reports a CORS
  error in the console on every page load (`clean-boot`).
- **What it exposes:** a static file shipped in the image (the app's name, colours and icon
  paths). No user data and no setting of this wiki.
- **Why it cannot be used to reach anything else:** `location =` is an exact match on the
  path after nginx has normalised it (`..`, `//` and %-escapes are resolved before matching),
  so `/_assets/manifest.json/../x` is `/_assets/x` and goes to the gate; and the backend is
  always asked for that one fixed URI, never for what the client sent. The gate itself has no
  `ALLOWED_PATHS`. This is the layout of `Apps/Snapdrop`.
