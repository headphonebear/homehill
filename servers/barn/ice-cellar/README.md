# Ice Cellar 🧊

> **Ice Cellar** is the Homehill backup for barn: every room (Linux account) goes
> encrypted into a Hetzner Storage Box in Falkenstein. On a farm, an ice cellar is
> where things are kept cold and safe through the summer.

**In one sentence:** barn regularly copies the Claudes and the rooms into a cellar
outside the house. Each room has its own key, and nobody can look into another
room's compartment.

---

## What runs when

| Job | What | When | Status |
|---|---|---|---|
| **claudes** | The **head** (`~/.claude`: memory, conversations, settings) and the **workplace** of each Claude (e.g. `the_shed`, `porch`, `roofgarden`) | 5 min after boot, then **every 15 minutes** while barn is on | ✅ running |
| **zimmer** | The **whole home** of the room (photos, models, renders …) | **daily 20:00**, missed runs after the next boot, **throttled to ~25 Mbit/s** | ✅ running |
| **aufraeumen** | Thin out old snapshots (`forget`) and delete unneeded data (`prune`) | **once a week**, at the first boot of the week | ✅ running |

**Why two backups instead of one:** the memory of all Claudes together is about 1 MB
and the most valuable thing we have. The photos are 80 GB. In a single run, the
memory would have to wait for the photos. Separated, a Claude is never more than
15 minutes behind, even while 100 GB of photos are uploading at the same time.

**What is kept** (aufraeumen):

| | keep |
|---|---|
| claudes | everything from the last 24 h, then 1/day for 14 days, 1/week for 8 weeks, 1/month for 12 months |
| zimmer | 1/day for 7 days, 1/week for 8 weeks, 1/month for 12 months |

The first snapshots taken by hand (tag `first-run`) are never deleted.
While a room's zimmer run is unfinished, `prune` is skipped (see below).

---

## Where what lives

| What | Where | Public? |
|---|---|---|
| Script | this repo `ice-cellar.sh` → barn `/usr/local/sbin/ice-cellar` | yes |
| systemd units | this repo `systemd/` → barn `/etc/systemd/system/` | yes |
| Common exclude list | this repo `common.exclude` → barn `/etc/ice-cellar/common.exclude` | yes |
| **Lists per room** (`<room>.exclude`, `.paths`, `.claudes`) | **only** on barn `/etc/ice-cellar/` (700, root) | **no** |
| **Passwords** | barn `/root/.config/ice-cellar/<room>.pass` (600, root) + Bitwarden/Vaultwarden, group "Ice Cellar" | **no** |
| SSH key for the box | barn `/root/.ssh/ice_cellar_ed25519` + `/root/.ssh/config` (`Host ice-cellar`) + Bitwarden | **no** |
| Storage Box | Hetzner project `homehill`, `ice-cellar`, Falkenstein, BX21 (5 TB) | – |

**Why the lists per room are not in here:** this repo is public. The lists reveal
which sensitive files exist in which room and where.
`/etc/ice-cellar` is itself backed up into the cellar (via `coder.claudes`).
Should the lists ever be gone, **no data is lost**. They only decide what gets
backed up *from now on*. A restore needs only the SSH key and the password.

**Layout in the cellar:** `<host>/<room>`, e.g. `barn/coder`. External drives get
their own name (e.g. `granary/`), because they don't belong to any one machine.

**Other hosts get their own sub-account** (since 2026-12-07, first: owlhome, the
Bärin's PC). Hetzner locks a sub-account into one folder of the box, so owlhome,
locked into `owlhome/`, can neither see nor delete barn's compartments. Its
public key lives in `owlhome/.ssh/authorized_keys` on the box. On such a host,
`/root/.ssh/config` names the sub-account as `User` (account names of the box stay
out of this public repo: only in that file and in Bitwarden), and an empty marker file
`/etc/ice-cellar/subaccount` tells the script to drop the host prefix: inside the
sub-account the repo is just `<room>`, on the box it is still `owlhome/<room>`.
The same script, units and `common.exclude` run on every host.

---

## Check: Is it running?

```bash
# Which timers are active, when do they run next?
systemctl list-timers 'ice-cellar-*'

# Log of a room (start line, summary, errors; no line per file)
journalctl -u ice-cellar-claudes@coder -n 20
journalctl -u 'ice-cellar-zimmer@*' --since today

# Did anything fail?
systemctl list-units --failed 'ice-cellar-*'

# Which snapshots does a room have?
sudo restic -r sftp:ice-cellar:barn/coder --password-file /root/.config/ice-cellar/coder.pass snapshots
```

## Start by hand

```bash
# One Claude right now
sudo systemctl start ice-cellar-claudes@coder

# A whole room (runs in the background, even if the terminal closes)
sudo systemctl start --no-block ice-cellar-zimmer@stefan
journalctl -fu ice-cellar-zimmer@stefan

# Just look at what would happen
sudo ICE_CELLAR_DRY_RUN=1 ice-cellar zimmer stefan
```

**Large first runs** (e.g. photos, ~70 GB ≈ 4 h) start by hand on an evening when
barn stays on long enough. If the machine gets shut down mid-run, nothing breaks
and no snapshot is created. The data uploaded so far stays on the box, so the
next run re-reads all files but only uploads what is still missing. A big run can
therefore be spread over several evenings.

**Unfinished zimmer runs are protected from housekeeping:** `prune` deletes all
data that no snapshot points to, and that includes a half-done upload (happened
2026-12-14: owlhome/tinkerbearin lost 83 GiB, two evenings of uploading). So
`zimmer` writes `/var/lib/ice-cellar/<room>.zimmer-unfinished` before it starts
and removes it only once a snapshot is saved. While the note is there,
`aufraeumen` only thins out snapshots and skips `prune` until the next week.

**Shut down during housekeeping:** `aufraeumen` holds an *exclusive* lock on the
room's compartment. On shutdown, systemd stops restic and its ssh connection at the
same moment, so the lock stays behind on the box (happened 2026-12-07: tinkerbear
had no backup for 20 hours). Since then every run starts with `restic unlock`,
which removes only stale locks (dead process on this host), so the room heals itself
on its next run. By hand, if ever needed:

```bash
sudo restic -r sftp:ice-cellar:barn/<room> --password-file /root/.config/ice-cellar/<room>.pass unlock
```

---

## Getting things back 🔑

You need: the **SSH key** for the box and the **password of the room**. Both live in
Bitwarden ("Ice Cellar · SSH · …" / "Ice Cellar · restic · <room>@barn").

**Individual files or folders** (e.g. yesterday's memory):

```bash
R="sudo restic -r sftp:ice-cellar:barn/coder --password-file /root/.config/ice-cellar/coder.pass"
$R snapshots --tag claudes                     # pick a point in time
$R ls <snapshot-id> /home/coder/.claude/projects   # look around
$R restore <snapshot-id> --target /var/tmp/restore \
   --include /home/coder/.claude/projects/-home-coder-projects-homehill/memory
```

Always **as root**, so owners and permissions are preserved. Restore into a
**separate folder** (`--target`) and copy over from there, never directly over the original.

**When barn is completely gone:**
1. Set up the new machine, install restic.
2. Put the SSH key from Bitwarden at `/root/.ssh/ice_cellar_ed25519` (600) and create the `Host ice-cellar` entry in `/root/.ssh/config` (see above).
3. Put the password of a room into `/root/.config/ice-cellar/<room>.pass` (600).
4. **First get `/etc/ice-cellar` back** from `barn/coder` (tag `claudes`), so the lists are back.
5. Then restore each room: `restic restore latest --tag zimmer --target /`.
6. **After that, every Claude still lacks its tools:** `~/.claude.json` (MCP servers with tokens) and `~/.claude/.credentials.json` (login) are deliberately **not** in the cellar. Log in again with `/login`, set up the MCP servers again with the tokens from Bitwarden.
7. Installed software (`.venv`, Blender, models, …) is not in the cellar either. It gets installed again.

The restore was tested on 2026-11-26 (partial restore + `restic check --read-data`, no errors).

---

## Add a new room

1. In Bitwarden: `Ice Cellar · restic · <room>@barn` (generated password).
2. On barn: `sudo install -m 600 /dev/stdin /root/.config/ice-cellar/<room>.pass` → paste the password, Ctrl+D.
3. Create the repo: `sudo restic -r sftp:ice-cellar:barn/<room> --password-file /root/.config/ice-cellar/<room>.pass init`
4. Write the lists in `/etc/ice-cellar/`: `<room>.exclude` (what stays out), optionally `<room>.paths` (extra folders outside the home), `<room>.claudes` (workplace of the Claude).
5. Dry run: `sudo ICE_CELLAR_DRY_RUN=1 ice-cellar zimmer <room>`. Check the size, check for secrets (`-vv` shows every file).
6. First run by hand, then enable the timers:
   `sudo systemctl enable --now ice-cellar-{claudes,aufraeumen}@<room>.timer`

## Install / update on barn

```bash
cd ~/projects/homehill/servers/barn/ice-cellar
sudo install -m 755 ice-cellar.sh /usr/local/sbin/ice-cellar
sudo install -d -m 700 /etc/ice-cellar
sudo install -m 600 common.exclude /etc/ice-cellar/common.exclude
sudo install -m 644 systemd/* /etc/systemd/system/
sudo systemctl daemon-reload
```

---

## Known gaps

- **Open WebUI (ai)** is a SQLite database that gets copied during operation. It usually works, but isn't guaranteed. Better: a clean `sqlite3 .backup` before the run.
- **No monitoring yet.** Planned: barn reports "last successful snapshot per room", and Prometheus on Orchard raises an alarm when it gets too old. Two views (Stefan 2026-12-07): one with every detail for the SRE bear, and a simple one for the Bärin that only says: all good / fixes itself / the SRE bear should take a look.
- **Dynamic throttle** (idea): permanently a little bandwidth, more when idle, everything when nobody needs the line.
- **Not covered by Ice Cellar here:** granary (music, its own trigger when the drive is plugged in), owlhome (the Bärin, by appointment), chick (Postgres `studio`), Orchard/Outline (to S3).

*Built by Stefan 🐻 & Claude (`coder`) 🤖, 2026-11-24 to 2026-12-01. Overview in German: Outline „🧊 Ice Cellar — Backup (verifiziert)“, collection Homehill.*
