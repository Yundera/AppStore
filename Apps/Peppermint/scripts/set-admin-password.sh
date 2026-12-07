#!/usr/bin/env bash
# Sets Peppermint's administrator password (admin@admin.com) to PEPPERMINT_ADMIN_PASSWORD
# through Peppermint's own REST API, run inside the app container with its own Node.
#
# Two callers:
# - the `set-admin-password` started step: the account still has the image's seed
#   password (apps/api/src/prisma/seed.js; it is public and documented upstream,
#   and this script exists to replace it). Nothing to do when the generated password
#   already works, or when neither works (the owner has changed it in the app).
# - the credential's `change` script: OLD_PEPPERMINT_ADMIN_PASSWORD is the current one;
#   failing to apply it exits non-zero, so Maison keeps the old value.
set -euo pipefail

MODE=step
if [ -n "${OLD_PEPPERMINT_ADMIN_PASSWORD:-}" ]; then MODE=change; fi
export PEPPERMINT_PW_MODE="$MODE"

compose exec -T -e PEPPERMINT_ADMIN_PASSWORD -e OLD_PEPPERMINT_ADMIN_PASSWORD \
  -e PEPPERMINT_PW_MODE peppermint-app node - <<'JS'
const api = "http://127.0.0.1:5003/api/v1";
const email = "admin@admin.com";
const UPSTREAM_SEED_PASSWORD = "1234"; // public default from the image's seed.js
const next = process.env.PEPPERMINT_ADMIN_PASSWORD;
const mode = process.env.PEPPERMINT_PW_MODE;
const old = mode === "change" ? process.env.OLD_PEPPERMINT_ADMIN_PASSWORD : UPSTREAM_SEED_PASSWORD;
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function login(password) {
  const r = await fetch(api + "/auth/login", {
    method: "POST",
    headers: { "content-type": "application/json" },
    body: JSON.stringify({ email, password }),
  });
  if (!r.ok) return null;
  return (await r.json()).token || null;
}

(async () => {
  if (!next) { console.error("PEPPERMINT_ADMIN_PASSWORD is empty"); process.exit(1); }
  // The API listens only after its migrations and seed have run.
  let up = false;
  for (let i = 0; i < 120 && !up; i++) {
    try { await fetch(api + "/auth/check"); up = true; } catch (e) { await sleep(5000); }
  }
  if (!up) { console.error("Peppermint API did not come up"); process.exit(1); }

  if (await login(next)) { console.log("administrator password already set"); return; }
  const token = await login(old);
  if (!token) {
    if (mode === "change") { console.error("current password rejected; nothing changed"); process.exit(1); }
    console.log("administrator password was changed in the app; leaving it alone");
    return;
  }
  const r = await fetch(api + "/auth/reset-password", {
    method: "POST",
    headers: { "content-type": "application/json", authorization: "Bearer " + token },
    body: JSON.stringify({ password: next }),
  });
  if (!r.ok || !(await login(next))) { console.error("password reset failed: HTTP " + r.status); process.exit(1); }
  console.log("administrator password set");
})().catch((e) => { console.error(e); process.exit(1); });
JS
