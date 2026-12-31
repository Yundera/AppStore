# Two things no `secrets` generator can produce: the recovery phrases (BIP-39 words with a
# checksum), and the defaults of the two redundancy settings shown in App settings › Env.
new_phrase() {
  local out phrase
  out=$(docker run --rm --network none --entrypoint indexd ghcr.io/siafoundation/indexd:0.6.6 seed)
  phrase=$(printf '%s\n' "$out" | sed -n 's/^Recovery Phrase: *//p')
  [ "$(printf '%s' "$phrase" | wc -w)" -eq 12 ] || { echo "indexd did not return a 12-word phrase" >&2; return 1; }
  printf '%s' "$phrase"
}

keep() { # keep NAME VALUE: into .env (only if absent there) and into this up's templates
  echo "$1=$2" >> "$MAISON_ENV"
  echo "$1=$2" >> "$MAISON_OUTPUT"
}

if [ -z "${SIA_WALLET_PHRASE:-}" ]; then
  # A database without its phrase is another wallet's: a new phrase would lose that money.
  if [ -n "$(ls -A "$APP_DIR/db" 2>/dev/null)" ]; then
    echo "The Sia database exists but SIA_WALLET_PHRASE is missing from .env. Put the wallet's recovery phrase back there." >&2
    exit 1
  fi
  phrase=$(new_phrase)
  keep SIA_WALLET_PHRASE "$phrase"
fi
if [ -z "${SIA_DATA_PHRASE:-}" ]; then
  if [ -e "$APP_DIR/s3d/s3d.db" ]; then
    echo "The S3 gateway's database exists but SIA_DATA_PHRASE is missing from .env. Put the backup data's recovery phrase back there." >&2
    exit 1
  fi
  phrase=$(new_phrase)
  keep SIA_DATA_PHRASE "$phrase"
fi
[ -n "${SIA_DATA_SHARDS:-}" ] || keep SIA_DATA_SHARDS 10
[ -n "${SIA_PARITY_SHARDS:-}" ] || keep SIA_PARITY_SHARDS 20
