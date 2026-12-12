# SickChill — Rationale

## Gate exemption: the web app manifest
The AppShield gate sets `ALLOWED_PATHS: "images/ico/site.webmanifest"`. Every SickChill page
links that manifest, and browsers fetch a manifest without cookies, so behind the gate it was
redirected to the SSO login and the blocked cross-origin redirect showed as a console error on
every load. The file is static and the same in every install: the app name, theme colours, a
start URL and icon file names. No show, setting, API key or other data is in it. The exemption
matches that one path; every other path, including the icons and the API, stays behind the gate.

## Image choice
The listing uses the SickChill project's own image, `sickchill/sickchill`, not LinuxServer's
`lscr.io/linuxserver/sickchill`. LinuxServer deprecated its image in July 2025 and its last build
is SickChill 2024.3.1, whose TheTVDB client still uses the retired v3 API: on that build every
"Add New Show" search returns no results, so the app cannot be used. Upstream moved to TVDB v4 in
2026.9.18 and publishes multi-arch (amd64 + arm64) images for every release. The upstream image
also documents running under any uid, so the backend runs as `$PUID:$PGID` with no root step.
