# Keeps the columns of MicroBin's `pasta` table in the order MicroBin 2.1.4 reads them.
#
# On every start 2.1.4 loads the table with `SELECT *` and takes `pasta_type`, then
# `attachments`, by position, but the table it creates itself has the two the other way
# round. After a restart or a restore, uploads then lose every file but the first, URL
# redirects stop working and /list is empty. MicroBin keeps a table that already exists,
# so this creates it in the right order, or rebuilds one MicroBin made. Fixed upstream in
# 2.2.0, which names the columns: this step can go with that update.
#
# Safe to rerun: a table that has the line below is left alone.
grep -qsF 'pasta_type TEXT NOT NULL, attachments TEXT' "$APP_DIR/data/database.sqlite" && exit 0

# On an update MicroBin is still running, with the badly loaded rows in memory. The
# stack-up that follows starts it again.
if [ -n "$(docker ps -q --filter 'name=^microbin-backend$')" ]; then
  docker stop microbin-backend
fi

docker run --rm -i --network none --user "$PUID:$PGID" -v "$APP_DIR/data:/data" \
  python:3.14.11-alpine3.25 python - <<'PY'
import sqlite3

COLUMNS = """id, content, file_name, file_size, extension, read_only, private, editable,
    encrypt_server, encrypt_client, encrypted_key, created, expiration, last_read,
    read_count, burn_after_reads, pasta_type, attachments"""

db = sqlite3.connect("/data/database.sqlite", isolation_level=None)
# One transaction: a failure leaves the database as it was.
db.execute("BEGIN IMMEDIATE")
existing = db.execute("SELECT 1 FROM sqlite_master WHERE name = 'pasta'").fetchone()
if existing:
    db.execute("ALTER TABLE pasta RENAME TO pasta_old")
# MicroBin's own definition, with the last two columns swapped.
db.execute("""CREATE TABLE pasta (
    id INTEGER PRIMARY KEY,
    content TEXT NOT NULL,
    file_name TEXT,
    file_size INTEGER,
    extension TEXT NOT NULL,
    read_only INTEGER NOT NULL,
    private INTEGER NOT NULL,
    editable INTEGER NOT NULL,
    encrypt_server INTEGER NOT NULL,
    encrypt_client INTEGER NOT NULL,
    encrypted_key TEXT,
    created INTEGER NOT NULL,
    expiration INTEGER NOT NULL,
    last_read INTEGER NOT NULL,
    read_count INTEGER NOT NULL,
    burn_after_reads INTEGER NOT NULL,
    pasta_type TEXT NOT NULL, attachments TEXT
)""")
if existing:
    db.execute(f"INSERT INTO pasta ({COLUMNS}) SELECT {COLUMNS} FROM pasta_old")
    db.execute("DROP TABLE pasta_old")
    # An upload opened after a restart was saved back with its attachment list (or
    # "null") as its type: put the list back and work the type out again.
    db.execute("""UPDATE pasta SET
        attachments = CASE WHEN pasta_type LIKE '[%' THEN pasta_type ELSE attachments END,
        pasta_type = CASE WHEN content LIKE 'http%://%' AND instr(content, ' ') = 0
            AND instr(content, char(10)) = 0 THEN 'url' ELSE 'text' END
        WHERE pasta_type NOT IN ('text', 'url')""")
db.execute("COMMIT")
PY
