# Connects the S3 gateway to this app's own indexer, then creates its S3 key. Safe to rerun:
# each part checks what is already there.
if [ ! -e "$APP_DIR/s3d/.authorized" ]; then
  # indexd accepts a pre-authorized key only when the request is signed with it (Ed25519 over a
  # BLAKE2b-256 hash). Python's standard library has the hash, and the signature is RFC 8032.
  docker run --rm -i --network container:sia \
    -e SIA_ADMIN_PASSWORD -e SIA_PREAUTHORIZED_KEY python:3.14.11-alpine3.25 python - <<'PY'
import base64, hashlib, json, os, struct, time, urllib.error, urllib.request

P = 2**255 - 19
L = 2**252 + 27742317777372353535851937790883648493
D = -121665 * pow(121666, -1, P) % P

def add(a, b):
    e = (a[1] - a[0]) * (b[1] - b[0]) % P
    f = (a[1] + a[0]) * (b[1] + b[0]) % P
    g = 2 * a[3] * b[3] * D % P
    h = 2 * a[2] * b[2] % P
    w, x, y, z = f - e, h - g, h + g, f + e
    return (w * x % P, y * z % P, x * y % P, w * z % P)

def mul(s, p):
    q = (0, 1, 1, 0)
    while s:
        if s & 1:
            q = add(q, p)
        p = add(p, p)
        s >>= 1
    return q

def base():
    y = 4 * pow(5, -1, P) % P
    x2 = (y * y - 1) * pow(D * y * y + 1, -1, P) % P
    x = pow(x2, (P + 3) // 8, P)
    if (x * x - x2) % P:
        x = x * pow(2, (P - 1) // 4, P) % P
    if x & 1:
        x = P - x
    return (x, y, 1, x * y % P)

def pack(p):
    z = pow(p[2], -1, P)
    x, y = p[0] * z % P, p[1] * z % P
    return (y | (x & 1) << 255).to_bytes(32, "little")

def num(b):
    return int.from_bytes(hashlib.sha512(b).digest(), "little") % L

def sign(seed, msg):
    h = hashlib.sha512(seed).digest()
    a = int.from_bytes(h[:32], "little") & ((1 << 254) - 8) | (1 << 254)
    pub = pack(mul(a, base()))
    r = num(h[32:] + msg)
    R = pack(mul(r, base()))
    s = (r + num(R + pub + msg) * a) % L
    return pub, R + s.to_bytes(32, "little")

auth = "Basic " + base64.b64encode((":" + os.environ["SIA_ADMIN_PASSWORD"]).encode()).decode()

def call(method, path, body=None):
    req = urllib.request.Request("http://127.0.0.1:9980/api" + path, method=method,
                                 data=None if body is None else json.dumps(body).encode(),
                                 headers={"Authorization": auth})
    with urllib.request.urlopen(req, timeout=20) as res:
        return res.read()

for attempt in range(60):
    try:
        call("GET", "/state")
        break
    except (urllib.error.URLError, OSError):
        time.sleep(2)
else:
    raise SystemExit("the indexer did not answer within two minutes")

def text(s):
    return struct.pack("<Q", len(s)) + s.encode()

seed = bytes.fromhex(os.environ["SIA_PREAUTHORIZED_KEY"])
pub, _ = sign(seed, b"")
key = json.loads(call("POST", "/apps/connect/keys", {"description": "S3 gateway", "quota": "default"}))["key"]
expires, uses = int(time.time()) + 86400, 3
digest = hashlib.blake2b(text("indexd/preauthorized-key/create/v1") + pub + text(key)
                         + struct.pack("<QQ", expires, uses) + b"\0", digest_size=32).digest()
try:
    call("POST", "/apps/preauthorized/keys", {
        "publicKey": "ed25519:" + pub.hex(), "signature": sign(seed, digest)[1].hex(), "connectKey": key,
        "expiration": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime(expires)), "totalUses": uses})
except urllib.error.HTTPError as e:
    raise SystemExit(f"the indexer refused the gateway's key: {e.code} {e.read().decode()}")
PY
  touch "$APP_DIR/s3d/.authorized" # the gateway's entrypoint waits for this file
fi

for attempt in $(seq 60); do
  users=$(compose exec sia-s3 s3d users list 2>/dev/null) && break
  users=
  sleep 2
done
[ -n "$users" ] || { echo "the S3 gateway did not start within two minutes" >&2; exit 1; }
printf '%s\n' "$users" | grep -qx admin || compose exec sia-s3 s3d users create admin
keys=$(compose exec sia-s3 s3d keys list admin)
if ! printf '%s\n' "$keys" | grep -q "^$SIA_S3_ACCESS_KEY"; then
  compose exec -e SIA_S3_ACCESS_KEY -e SIA_S3_SECRET_KEY sia-s3 \
    sh -c 's3d keys create --access-key "$SIA_S3_ACCESS_KEY" --secret-key "$SIA_S3_SECRET_KEY" admin' >/dev/null
fi
