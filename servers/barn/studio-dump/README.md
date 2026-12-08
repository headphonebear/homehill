# studio-dump 🐥➜🧊

Once a day, barn fetches **mk3's database from chick** and puts it where the
Ice Cellar already looks. Since 2026-12-08.

## Why

chick is a **dev server** and is allowed to go up in smoke (see
[`servers/chick/README.md`](../../chick/README.md), section "A dev server").
Almost everything on it can be rebuilt: the catalog in `public` comes back from
the FLACs, Valkey is a cache, the runner is a cache. The one exception is mk3's
own curation in the schema `studio` (artist verdicts, wishlist): a few MB of
handwork that exists nowhere else.

Two ways were on the table: give chick an Ice Cellar room of its own, or let mk3
take its data home. We chose the second (Stefan, 2026-12-08). The data belongs
to mk3, the tunnel and the password were already there, and chick needs no
restic and no OpenRC flavour of the Ice Cellar.

## How

| Piece | Where on barn | What it does |
|-------|---------------|--------------|
| [`studio-dump.sh`](studio-dump.sh) | `/usr/local/bin/studio-dump` | own SSH tunnel on port 15432 → `pg_dump` of the database `mk3` as role `studio` → `~mk3/studio/dumps/mk3-<date>.sql`, keeps 7 |
| [`studio-dump.service`](studio-dump.service) | `/etc/systemd/system/` | runs it as user `mk3` |
| [`studio-dump.timer`](studio-dump.timer) | `/etc/systemd/system/` | daily at 22:00, caught up after boot (`Persistent=true`) |

`~mk3/studio` is the workplace of the mk3 room, so the Ice Cellar's `claudes`
run takes each new dump to the Storage Box within 15 minutes. Older history
lives there, not in the 7 local files.

The script refuses to replace anything if the dump has no
`studio.artist_verdicts`, and the unit fails visibly
(`systemctl --failed`, `journalctl -u studio-dump`).

## Install / update

```bash
sudo install -m 755 servers/barn/studio-dump/studio-dump.sh /usr/local/bin/studio-dump
sudo install -m 644 servers/barn/studio-dump/studio-dump.{service,timer} /etc/systemd/system/
sudo systemctl daemon-reload
sudo systemctl enable --now studio-dump.timer
```

## Restore

Into an empty database, with the roles `mk3` and `studio` already there:

```bash
psql -h <postgres> -U mk3 -d <empty db> -f mk3-<date>.sql
```

On Postgres 16 expect exactly **one** error, `unrecognized configuration
parameter "transaction_timeout"`: barn's `pg_dump` is version 18 and sets a
parameter 16 doesn't know. Everything else loads.

Tested 2026-12-08 in a throwaway `postgres:16-alpine`: 1755 albums,
22671 tracks, 845 verdicts, 33 wishes, all there. The first dump went to
the cellar in the same evening's `claudes` run.
