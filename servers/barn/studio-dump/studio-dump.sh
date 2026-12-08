#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════════════╗
# ║ studio-dump 🐥➜🧊: fetch mk3's database from chick onto barn          ║
# ╚══════════════════════════════════════════════════════════════════════╝
# Runs as user mk3 on barn (studio-dump.service, once a day).
# Opens its own SSH tunnel to chick, dumps the whole database `mk3` with the
# role `studio`, writes it to ~mk3/studio/dumps/ and closes the tunnel again.
# From there the Ice Cellar picks it up: ~mk3/studio is the workplace of the
# mk3 room (mode "claudes", every 15 minutes).
#
# WHY pull to barn instead of a backup on chick (Stefan 2026-12-08): chick is a
# dev server and may go up in smoke at any time. The only thing there that
# cannot be rebuilt is mk3's own curation (schema `studio`: verdicts, wishlist).
# It belongs to mk3, so mk3 takes it home. chick needs no backup of its own,
# no restic, no second Ice Cellar flavour for Alpine/OpenRC.
#
# WHY the whole database, not just `studio`: it is ~8 MB. With the catalog in
# the same file a restore needs no re-index of the FLACs first.
#
# Needs (all already there for mk3's own work since 2026-11-07):
#   ~/.ssh/mk3                          tunnel key (chick only allows a forward to 5432)
#   ~/.config/homehill/secrets.env      STUDIO_PG_PASSWORD
#
# Restore into an empty database (roles mk3 + studio must exist):
#   psql -h <postgres> -U mk3 -d <empty db> -f mk3-<date>.sql
# Expect exactly ONE error on Postgres 16: `unrecognized configuration parameter
# "transaction_timeout"`. barn's pg_dump is 18 and sets a parameter 16 does not
# know; everything else loads. So no ON_ERROR_STOP here. Tested 2026-12-08 in a
# throwaway postgres:16-alpine: 1755 albums, 22671 tracks, 845 verdicts, 33 wishes.
set -euo pipefail
umask 077               # the dump is mk3's business, not every account's on barn

DEST=$HOME/studio/dumps
KEEP=7                 # daily files kept here; older history lives in the Ice Cellar
PORT=15432             # WHY not 5432: mk3's interactive tunnel uses that one
CHICK=mk3@chick.homehill.de

die() { echo "studio-dump: $*" >&2; exit 1; }

mkdir -p "$DEST"
set -a; . "$HOME/.config/homehill/secrets.env"; set +a
[[ -n ${STUDIO_PG_PASSWORD:-} ]] || die "STUDIO_PG_PASSWORD missing in secrets.env"

ssh -i "$HOME/.ssh/mk3" -o IdentitiesOnly=yes -o BatchMode=yes \
    -o ExitOnForwardFailure=yes -o ConnectTimeout=10 \
    -N -L "$PORT:127.0.0.1:5432" "$CHICK" &
tunnel=$!
trap 'kill "$tunnel" 2>/dev/null || true' EXIT

for _ in $(seq 30); do
  pg_isready -q -h 127.0.0.1 -p "$PORT" && break
  kill -0 "$tunnel" 2>/dev/null || die "tunnel to chick did not come up"
  sleep 0.5
done
pg_isready -q -h 127.0.0.1 -p "$PORT" || die "postgres on chick not reachable"

out=$DEST/mk3-$(date +%F).sql
tmp=$out.part
PGPASSWORD=$STUDIO_PG_PASSWORD pg_dump --no-password \
  -h 127.0.0.1 -p "$PORT" -U studio -d mk3 > "$tmp"

# WHY these checks: a dump that "worked" but lacks the curation would be the
# worst kind of backup. Look for the table that matters before replacing anything.
grep -q '^COPY studio.artist_verdicts ' "$tmp" || { rm -f "$tmp"; die "dump has no studio.artist_verdicts"; }
mv "$tmp" "$out"

# keep the newest $KEEP dumps
ls -1t "$DEST"/mk3-*.sql | tail -n +$((KEEP + 1)) | xargs -r rm -f --

echo "studio-dump: $out ($(du -h "$out" | cut -f1))"
