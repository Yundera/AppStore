# RomM — Rationale

## What exception is requested

The `romm` service runs as root (no `user:`), as the upstream image does (rule D1: it touches its own app folder only).

## Why it is necessary

`rommapp/romm` is an s6-overlay image that runs nginx, gunicorn, the RQ task workers and an internal Valkey in one container, and sets up their runtime directories at start. Upstream documents no non-root mode for it.

## Mitigations

Every bind mount is under `/DATA/AppData/romm/`. No user folder, no Docker socket, no added capability, no published port. The database is on the app's own network only.

## Data protection

All state is bound into the app folder: `library` (games), `resources` (artwork), `assets` (saves, states), `config`, `sync`, `logs`, `redis-data` (task queue) and `db` (MariaDB).
