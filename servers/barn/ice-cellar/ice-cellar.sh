#!/usr/bin/env bash
# ╔══════════════════════════════════════════════════════════════════════╗
# ║ Ice Cellar 🧊: back up one room on barn into the Hetzner Storage Box ║
# ╚══════════════════════════════════════════════════════════════════════╝
#
# Usage:   ice-cellar <mode> <account>
#   mode   claudes     head + workplace of the Claude in this room (small, often)
#          zimmer      the whole home (large, rarely, with upload throttle)
#          aufraeumen  thin out old snapshots (forget) and delete data (prune)
#   account e.g. coder, ai, tinkerbear
#
# Installed as /usr/local/sbin/ice-cellar and called by the systemd units
# ice-cellar-{claudes,zimmer,aufraeumen}@.service. Runs as root.
#
# WHY two backup modes instead of one (Stefan, 2026-12-01):
#   The Claudes' memory is tiny (~1 MB in total) and the most valuable thing we
#   have. Photos and renders are big. In a single run, memory would have to wait
#   for every 100 GB photo upload. Separated, "claudes" runs every 15 minutes,
#   independent of how long "zimmer" takes.
#
# WHY both modes write into the SAME repo (barn/<account>):
#   One key per room, no second password. restic deduplicates across both,
#   and snapshots are told apart by tag (--tag claudes / zimmer).
#   Concurrent backups into one repo are fine (restic only takes a shared lock).
#
# Files (outside this repo, see README):
#   /root/.config/ice-cellar/<account>.pass  restic password      (Bitwarden: "Ice Cellar · restic · <account>@barn")
#   /etc/ice-cellar/common.exclude           common excludes      (copy of common.exclude from this repo)
#   /etc/ice-cellar/<account>.exclude        room's excludes      (PRIVATE, not in the public repo)
#   /etc/ice-cellar/<account>.paths          extra paths, zimmer  (optional, e.g. /srv for ai)
#   /etc/ice-cellar/<account>.claudes        workplaces, claudes  (optional, e.g. the_shed, porch)
#   /etc/ice-cellar/subaccount               marker, see REPO_PATH below (optional, e.g. owlhome)
#   /var/lib/ice-cellar/<account>.zimmer-unfinished
#                                            written by zimmer, see STATE_DIR below (no need to touch)
#
# Optional env:
#   ICE_CELLAR_CONF_DIR      different config directory (for tests)
#   ICE_CELLAR_LIMIT_UPLOAD  upload throttle in KiB/s (0/empty = unthrottled)
#   ICE_CELLAR_DRY_RUN=1     only show what would happen

set -euo pipefail

# WHY overridable: so we can test drafts before they move to /etc.
CONF_DIR=${ICE_CELLAR_CONF_DIR:-/etc/ice-cellar}
PASS_DIR=/root/.config/ice-cellar
# WHY the host name in the repo path: the cellar is laid out as <host>/<account>
# (decided 2026-11-24), so that equally named accounts on two machines never
# end up in the same repo.
HOST=$(hostname -s)

die() { echo "ice-cellar: $*" >&2; exit 1; }

[[ $# -eq 2 ]] || die "usage: ice-cellar <claudes|zimmer|aufraeumen> <account>"
MODE=$1
ACCOUNT=$2

# WHY so strict: the name ends up in paths (/home/$ACCOUNT, repo name).
[[ $ACCOUNT =~ ^[a-z][a-z0-9_-]*$ ]] || die "invalid account name: $ACCOUNT"
[[ $EUID -eq 0 ]] || die "must run as root"

# WHY the "subaccount" marker (2026-12-07): owlhome logs into its OWN Storage Box
# sub-account, which Hetzner locks into the box folder owlhome/. It cannot see or
# delete barn's compartments. Inside that account the path is just <account>, and
# on the box it still ends up as <host>/<account>. barn uses the main account and
# keeps the host prefix. A file instead of an environment variable, so that a
# manual run with sudo finds the same path as the systemd units.
if [[ -e $CONF_DIR/subaccount ]]; then
  REPO_PATH=$ACCOUNT
else
  REPO_PATH=$HOST/$ACCOUNT
fi

HOME_DIR=/home/$ACCOUNT
PASS_FILE=$PASS_DIR/$ACCOUNT.pass
[[ -d $HOME_DIR ]]  || die "no home: $HOME_DIR"
[[ -r $PASS_FILE ]] || die "no password file: $PASS_FILE"

DRY=()
[[ ${ICE_CELLAR_DRY_RUN:-0} == 1 ]] && DRY=(--dry-run)

# WHY a "zimmer unfinished" note (2026-12-17): a big zimmer run that gets cut
# off (owlhome is shut down every evening) leaves its uploaded data on the box
# without a snapshot. The next run picks that data up again, so the upload goes
# on where it stopped. But to prune, data without a snapshot is garbage: on
# 2026-12-14 the weekly aufraeumen deleted 83 GiB of tinkerbearin's first run,
# two evenings of uploading. So zimmer writes this note before it starts and
# removes it only when restic has saved a snapshot. While the note is there,
# aufraeumen only thins out snapshots and leaves the data alone.
# On local disk, not on the box: it must survive a reboot, and it describes
# this machine's unfinished run.
STATE_DIR=/var/lib/ice-cellar
UNFINISHED=$STATE_DIR/$ACCOUNT.zimmer-unfinished

# Shared by all modes: which compartment, which key.
# WHY --retry-lock: "aufraeumen" briefly locks the compartment exclusively. A
# "claudes" run that lands in those minutes should wait instead of failing.
repo=(
  -r "sftp:ice-cellar:$REPO_PATH"         # "ice-cellar" = host alias in /root/.ssh/config
  --password-file "$PASS_FILE"
  --retry-lock 10m
)

# WHY unlock first (2026-12-07): shutting barn down during "aufraeumen" left an
# exclusive lock behind. systemd sends SIGTERM to restic AND its ssh connection
# at the same moment, so restic can no longer delete its lock on the box. Every
# later run for that room then waited 10 minutes and failed, for 20 hours, until
# someone noticed. Shutdowns will happen again, so the script heals itself.
# Safe: "unlock" (without --remove-all) only removes STALE locks. For a lock from
# this host, restic checks whether the process is still alive, so a run that is
# going on right now keeps its lock. If the box is unreachable this fails, and
# the run below fails with a clearer error anyway, so it is not fatal here.
if [[ ${#DRY[@]} -eq 0 ]]; then
  restic "${repo[@]}" unlock || echo "ice-cellar: unlock failed, continuing" >&2
fi

if [[ $MODE == aufraeumen ]]; then
  # ── Housekeeping (Stefan 2026-12-01) ──────────────────────────────────
  # WHY grouped by tag: "claudes" and "zimmer" get different rules. Grouping by
  # host+tags (instead of the default host+paths) keeps a changed workplace list
  # from splitting the series in two.
  # The first manual snapshots (tag "first-run" or none) are deliberately left
  # alone, since no filter matches them. They stay as the starting point.
  echo "ice-cellar: aufraeumen $ACCOUNT → $HOST/$ACCOUNT"
  # claudes: everything from the last 24 h, then 1/day for 14 days, 1/week for 8 weeks, 1/month for 12 months
  restic "${repo[@]}" forget "${DRY[@]}" --host "$HOST" --tag claudes --group-by host,tags \
    --keep-within 1d --keep-daily 14 --keep-weekly 8 --keep-monthly 12
  # zimmer: 1/day for 7 days, 1/week for 8 weeks, 1/month for 12 months
  restic "${repo[@]}" forget "${DRY[@]}" --host "$HOST" --tag zimmer --group-by host,tags \
    --keep-daily 7 --keep-weekly 8 --keep-monthly 12
  # WHY a separate prune: forget only crosses snapshots off the list, prune
  # actually deletes unneeded data.
  # Not while a zimmer run is unfinished (see UNFINISHED above): its uploaded
  # data has no snapshot yet and would be deleted. Prune waits for next week.
  if [[ -e $UNFINISHED ]]; then
    echo "ice-cellar: zimmer $ACCOUNT unfinished since $(date -r "$UNFINISHED" '+%F %R'), skipping prune"
    exit 0
  fi
  if [[ ${#DRY[@]} -eq 0 ]]; then
    exec restic "${repo[@]}" prune
  else
    exec restic "${repo[@]}" prune --dry-run
  fi
fi

# ── From here: backup (claudes | zimmer) ─────────────────────────────────
[[ -r $CONF_DIR/common.exclude ]] || die "missing: $CONF_DIR/common.exclude"

args=(
  backup "${DRY[@]}"
  --host "$HOST"
  --tag "$MODE"
  --one-file-system
  --exclude-caches
  --exclude-file "$CONF_DIR/common.exclude"
)
[[ -r $CONF_DIR/$ACCOUNT.exclude ]] && args+=(--exclude-file "$CONF_DIR/$ACCOUNT.exclude")

case $MODE in
  claudes)
    # WHY skip instead of error: not every room has a Claude (officer, stefan).
    # The unit should then end cleanly instead of reporting an error every 15 minutes.
    if [[ ! -d $HOME_DIR/.claude ]]; then
      echo "ice-cellar: $ACCOUNT has no ~/.claude, nothing to do"
      exit 0
    fi
    args+=("$HOME_DIR/.claude")
    [[ -r $CONF_DIR/$ACCOUNT.claudes ]] && args+=(--files-from "$CONF_DIR/$ACCOUNT.claudes")
    ;;
  zimmer)
    # WHY a lock: every room has its own timer, and they may fire at the same time
    # (e.g. after boot). Eight throttled uploads in parallel would still add up and
    # clog the line. The lock makes them queue up, one room after another.
    # "claudes" has no lock: those runs take seconds and must never wait.
    exec 9>/run/lock/ice-cellar-zimmer.lock
    echo "ice-cellar: zimmer $ACCOUNT waiting for its turn …"
    flock 9
    args+=("$HOME_DIR")
    [[ -r $CONF_DIR/$ACCOUNT.paths ]] && args+=(--files-from "$CONF_DIR/$ACCOUNT.paths")
    if [[ -n ${ICE_CELLAR_LIMIT_UPLOAD:-} && ${ICE_CELLAR_LIMIT_UPLOAD} != 0 ]]; then
      args+=(--limit-upload "$ICE_CELLAR_LIMIT_UPLOAD")
    fi
    ;;
  *)
    die "unknown mode: $MODE (claudes|zimmer|aufraeumen)"
    ;;
esac

echo "ice-cellar: $MODE $ACCOUNT → $HOST/$ACCOUNT"

if [[ $MODE == claudes || ${#DRY[@]} -gt 0 ]]; then
  exec restic "${repo[@]}" "${args[@]}"
fi

# zimmer, for real: note first, then upload (see UNFINISHED above).
# The note keeps the date of the first cut-off run, so the log says how long
# a room has been waiting.
mkdir -p "$STATE_DIR"
[[ -e $UNFINISHED ]] || touch "$UNFINISHED"
rc=0
restic "${repo[@]}" "${args[@]}" || rc=$?
# WHY also on 3: restic exits with 3 when it could not read some files, but
# the snapshot is saved, so nothing is left without one.
if [[ $rc -eq 0 || $rc -eq 3 ]]; then
  rm -f "$UNFINISHED"
fi
exit "$rc"
