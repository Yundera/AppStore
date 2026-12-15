// Mullvad Browser initial preferences, seeded once by the Yundera listing (create-if-absent:
// the browser keeps its own copy from here on, so a change made in Settings sticks).
// DNS over HTTPS (Mullvad DNS via Quad9) is tried first and falls back to the server's own
// resolver instead of failing every site when that service is unreachable (it is from some
// networks, e.g. in France). For strict DoH: Settings > Privacy & Security > DNS over HTTPS >
// Max Protection.
user_pref("network.trr.mode", 2);
