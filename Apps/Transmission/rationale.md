# Transmission — rationale

No CONTRIBUTING exception is claimed. This file only explains behaviour a reviewer will see.

## The 409 responses on first load

Opening the web UI shows a few `POST /transmission/rpc` → **409** in the network log. Chrome
lists them as "Failed to load resource". This is Transmission's documented CSRF protection, and
it is not an error. The daemon only accepts an RPC call that carries the current
`X-Transmission-Session-Id`. The first call from a new page cannot know that value yet, so it
gets a 409 that carries it. The web client then retries with the header, and the retry
succeeds (200). Upstream compiles this in (`REQUIRE_SESSION_ID` in
`libtransmission/rpc-server.cc`), and no setting turns it off.

The listing does not hide these responses. The only way to remove them would be a proxy that
answers the handshake on the browser's behalf, and that would switch off CSRF protection on an
API that can change download paths and run a post-download script.

## Login

Transmission's own HTTP basic authentication protects the web UI and the RPC API (one
listener, port 9091). LinuxServer's documented `USER`/`PASS` variables set
`rpc-authentication-required`, `rpc-username` and `rpc-password` on every start, and the
password is the per-install secret `TRANSMISSION_PASSWORD`. A wrong or missing password gets
401 on every path, including `/transmission/web/`.
