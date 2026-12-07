# Pi-hole — Rationale

## What exception is requested
The second route, `pihole-doh` (the DNS-over-HTTPS endpoint at `/dns-query`), answers without a login. The web interface (`pihole`, the first route) keeps Pi-hole's own mandatory password.

## Why it is necessary
DNS clients (browsers' *Secure DNS*, Android/iOS DoH profiles) cannot sign in to a resolver: RFC 8484 has no login step. Pi-hole speaks only plain DNS on port 53, which this listing does not publish (the host resolver usually holds the port, it is unreachable behind NAT or the tunnel, and on a public address it would be an open UDP resolver). DNS-over-HTTPS through the box's proxy is the only way devices can use it on every PCS.

## Mitigations
- The endpoint only resolves names; it cannot read or change Pi-hole's settings, lists or query log, which stay behind the web interface password.
- It is HTTPS over TCP through the box's proxy, so it cannot be used for UDP reflection/amplification like an open port 53.
- Every query is visible in Pi-hole's query log, and blocking applies to all of them.
- No port is published and no capability is added.

## Alternatives considered
- Publishing 53/udp+tcp on every address: conflicts with the host resolver, needs a public IP, and makes an open resolver. Left as a commented example bound to a LAN address.
- A secret path on the DoH endpoint: devices would need a per-install URL that nothing in the store can show them.

## Data protection
The endpoint holds no data. Pi-hole's state (`/etc/pihole`, `/etc/dnsmasq.d`) is in the app folder and behind the web interface password.
