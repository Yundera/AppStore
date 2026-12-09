#!/bin/bash
# Data migration 2: bring the database to Zipline 4.7.0's schema before 4.8.
#
# Zipline 4.8.0 replaced Prisma with Drizzle and only adopts a database whose
# Prisma history is complete up to 4.7.0 ("You must be on version 4.7.0 before
# updating to 4.8.0"); started on a 4.4 database it refuses to boot. This step
# runs with the app stopped, starts the app's own PostgreSQL on db/, and:
#   - no cluster, no Zipline tables, already on Drizzle, or already on 4.7.0
#       -> exit 0, nothing changed
#   - an older Prisma history -> boots Zipline 4.7.0 once on the same data,
#       waits for its migrations to finish, and stops it again.
set -euo pipefail

pg=postgres:15.20-alpine
zl=ghcr.io/diced/zipline:4.7.0
last=20260806081144_remove_version_api
probe="${AppID}-migration-${MIGRATION_ID}"
app="${probe}-app"

pgv="$(docker run --rm --network none --entrypoint cat -v "$APP_DIR/db:/d:ro" "$pg" /d/PG_VERSION 2>/dev/null || true)"
if [ -z "$pgv" ]; then
  echo "No PostgreSQL cluster in db/ yet: nothing to migrate."
  exit 0
fi

cleanup() {
  docker stop -t 30 "$app" >/dev/null 2>&1 || true
  docker rm -f "$app" >/dev/null 2>&1 || true
  docker stop -t 60 "$probe" >/dev/null 2>&1 || true
  docker rm -f "$probe" >/dev/null 2>&1 || true
}
cleanup
trap cleanup EXIT

docker run -d --name "$probe" --network none \
  -e POSTGRES_PASSWORD="$ZIPLINE_DB_PASSWORD" \
  -v "$APP_DIR/db:/var/lib/postgresql/data" \
  "$pg" >/dev/null

ready=""
for _ in $(seq 1 90); do
  if docker exec "$probe" pg_isready -U zipline -d zipline -q; then ready=1; break; fi
  sleep 2
done
if [ -z "$ready" ]; then
  echo "PostgreSQL did not come up on db/ within 3 minutes:" >&2
  docker logs --tail 20 "$probe" >&2 || true
  exit 1
fi

q() { docker exec "$probe" psql -U zipline -d zipline -Atc "$1"; }

if [ "$(q "SELECT to_regclass('drizzle.__drizzle_migrations') IS NOT NULL")" = "t" ]; then
  echo "Database already migrated to Drizzle (Zipline 4.8+): nothing to do."
  exit 0
fi
if [ "$(q "SELECT to_regclass('public._prisma_migrations') IS NOT NULL")" != "t" ]; then
  echo "No Zipline schema in the database yet: Zipline 4.8 creates it."
  exit 0
fi
done_sql="SELECT count(*) FROM public._prisma_migrations WHERE migration_name = '$last' AND finished_at IS NOT NULL AND rolled_back_at IS NULL"
if [ "$(q "$done_sql")" != "0" ]; then
  echo "Database already on the Zipline 4.7.0 schema: nothing to do."
  exit 0
fi

echo "Database predates Zipline 4.7.0: booting 4.7.0 once to apply its migrations."
docker run -d --name "$app" --network "container:$probe" \
  -e DATABASE_URL="postgres://zipline:${ZIPLINE_DB_PASSWORD}@127.0.0.1:5432/zipline" \
  -e CORE_SECRET="$ZIPLINE_CORE_SECRET" \
  -e CORE_HOSTNAME=127.0.0.1 -e CORE_PORT=3000 \
  -e DATASOURCE_TYPE=local -e DATASOURCE_LOCAL_DIRECTORY=/zipline/uploads \
  -v "$APP_DIR/uploads:/zipline/uploads" \
  -v "$APP_DIR/public:/zipline/public" \
  -v "$APP_DIR/themes:/zipline/themes" \
  "$zl" >/dev/null

for _ in $(seq 1 300); do
  if [ "$(q "$done_sql")" != "0" ]; then
    echo "Zipline 4.7.0 migrations applied."
    exit 0
  fi
  if [ "$(docker inspect -f '{{.State.Running}}' "$app" 2>/dev/null || echo false)" != "true" ]; then
    echo "Zipline 4.7.0 exited before its migrations finished:" >&2
    docker logs --tail 40 "$app" >&2 || true
    exit 1
  fi
  sleep 2
done
echo "Zipline 4.7.0 did not finish its migrations within 10 minutes:" >&2
docker logs --tail 40 "$app" >&2 || true
exit 1
