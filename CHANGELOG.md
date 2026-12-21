# 🏔️ homehill Changelog

All notable changes to the homehill homelab infrastructure will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project uses date-based versioning (YYYY.MM.DD).

## [Unreleased]
### Planned
- K3s 1.36 (after ArgoCD 3.5) on Orchard
- "How old is it?" monitoring across all hosts + Orchard
- Ansible for the standalone hosts
- Alert when a backup gets too old (barn rooms, Longhorn, outline-mirror)
- granary → Storage Box via rsync (by hand, resumable), together with mk3
- Move CNPG backups from `bearbackups` (Farhills) to `homehill-backups`, then retire the Farhills bucket
- Stage 2 of outline-mirror: a ready-to-start Outline on Orchard (needs a Homehill Authentik)

---

## [2026-12-21] "The Squid Changes Its Skin" 🦑🍎

### Changed
- **ArgoCD** chart 10.2.2 → 10.20.12 (v3.4.6 → **v3.6.6**, security fixes; the chart no longer ships new 3.4 patches). ArgoCD now renders with Helm 4 instead of Helm 3, so all apps were rendered with the binaries of both versions first: no differences. ArgoCD replaced itself within about a minute, no other service moved.
- ArgoCD `values.yaml`: the header no longer repeats the chart version, it kept going stale. `Chart.yaml` is the place to look.

### Maintenance
- **K3s certificates on apple renewed**, valid until 2027-12-21. K3s only renews them on start, and only within 120 days of expiry. Copied kubeconfigs are not renewed and must be fetched again.

---

## [2026-12-17] "Don't Sweep Up the Half-Carried Boxes" 🧊📦

### Fixed
- **Ice Cellar: housekeeping no longer deletes an unfinished upload.** owlhome is shut down every evening, so tinkerbearin's first room backup (~116 GiB) was meant to be spread over several evenings: restic keeps the uploaded data and the next run picks it up. Two evenings (2026-12-09 and 12-10) got cut off at shutdown, as planned. But on 2026-12-14 the weekly `aufraeumen` ran `prune`, which treats data without a snapshot as garbage, and deleted 83 GiB, both evenings of uploading. Now `zimmer` writes `/var/lib/ice-cellar/<room>.zimmer-unfinished` before it starts and removes it only once restic has saved a snapshot (exit 0, or 3 = some files unreadable). While the note is there, `aufraeumen` still thins out snapshots but skips `prune` until the next week. The note sits on the host's own disk, so it survives the reboots it is there for. This also covers later big runs, e.g. a pile of new camera videos that does not fit into one evening.

### Changed
- Ice Cellar README: a cut-off zimmer run does not "start over", it re-reads all files and uploads only what is still missing. Housekeeping section explains the new note.

---

## [2026-12-15] "Spring Cleaning in the Barn" 🧹

### Removed
- **Portainer on barn**, and with it barn's second GitOps mechanism. Its three Git stacks (`bookstack`, `dumbware`, `stirling_pdf`) polled `main` every 5 minutes and redeployed on *every* new commit, not only when their own files changed (e.g. 2026-12-10, right after PR #131). Portainer was an outdated 2.33 LTS, served plain HTTP on the LAN with the Docker socket mounted, and nobody used it. GitOps lives in ArgoCD on Orchard; barn is a workstation, not a server.
- **BookStack**, **Dumbware** (Kan, Do, Pad, Drop, Budget, Assets), the **local Grafana** and the **old barn Qdrant** (stopped since July; Qdrant lives on Orchard). Their folders `servers/barn/{portainer,bookstack,dumbware,qdrant}` are gone from the repo. Nothing in them was still needed.
- Leftovers from the ROCm days in January (old Open WebUI and Ollama data, an empty Stable Diffusion skeleton). barn's root partition went from 87 % to 64 % used, because Portainer had put its stacks' bind mounts under `/data` on `/`.

### Changed
- barn's README lists what really runs there now (Ollama + Open WebUI, Stirling-PDF) and says why there is no Portainer. The Ollama stack's comments no longer refer to Portainer or a local Grafana.

### Still on barn, for now
- **Stirling-PDF** keeps running as Portainer last deployed it from `servers/barn/stirling-pdf/` (its data still sits under `/data/compose/4`), until it moves to Orchard.

## [2026-12-10] Renovate Thursday 🔧

### Changed
- **NetBox v4.7.6 → v4.7.7** (chart 8.4.5) and its **Valkey 9.1.4 → 9.1.5** (security fixes). Replaces Renovate's PR #123, which bumped only the chart: `values.yaml` pinned the NetBox tag alone, so Renovate never saw the image, and the labels would have claimed v4.7.7 while v4.7.6 kept running. Both images now carry `repository` and `tag` side by side, so Renovate sees them from now on (same lesson as Vaultwarden, PR #109).
- **The last four databases move to `homehill-backups`** 🧊: Forgejo (hive), Memos, Vaultwarden and Isley sent their CNPG backups to `bearbackups` (Farhills project, hel1) until now. They now use the Homehill backup key and `homehill-backups/orchard/<app>` in Nürnberg, like NetBox and Cantina. The key was resealed for each namespace straight from NetBox's secret, so the plaintext was never shown. The Sealed-Secrets disaster-recovery copy moves along, and `SECRETS.md` says so. The point-in-time history starts fresh in the new bucket. Once the first nightly backups have landed there, `bearbackups` can be deleted.

## [2026-12-09] "Empty Shelves" 🗄️

### Added
- **NetBox skeleton** in `clusters/apps/netbox/data/`: `skeleton.yaml` holds the empty shelves (2 sites, 10 rooms, 12 device roles, 2 inventory item roles, 5 tags), `load.py` loads it over the API. Only creates and updates, never deletes; dry run unless `--apply`. Loaded under Claude's own NetBox account (view/add/change, no delete) with a v2 token, so the change log shows who did what. No devices or IPs yet: those come from the semi-automatic first fill.

## [2026-12-08] "The Chick May Explode" 🐥🧌💥

### Added
- **studio-dump** (`servers/barn/studio-dump/`): once a day barn fetches mk3's database from chick, through its own SSH tunnel as the read role `studio`, into `~mk3/studio/dumps/`. The Ice Cellar takes it from there with the mk3 room, so mk3's curation (845 artist verdicts, a wishlist) finally has a backup. Restore tested in a throwaway Postgres 16

### Changed
- **chick is declared a dev server that may go up in smoke.** Nothing lives only on chick: whoever keeps data there takes it home. chick itself gets no backup. The README lists what is on it and how each piece comes back

---

## [2026-12-07] "The Cellar Door Unlocks Itself" 🧊🔓

### Added
- **Ice Cellar: owlhome moves in** 🦉 (the Bärin's PC). For now the Claudes only: `bearin` and `tinkerbearin`, every 15 minutes, plus weekly housekeeping. The whole rooms follow on an evening when owlhome stays on long enough. Same script, units and `common.exclude` as barn, agreed with the Bärin: the whole home minus `snap`, caches and `Downloads`, because her new action cam and Blender work would outgrow any include list. Linux only, the Windows disk stays out
- **A Storage Box sub-account per extra host.** owlhome logs in with a sub-account of its own, locked into the box folder `owlhome/`: it can neither see nor delete barn's compartments (tested). A marker file `/etc/ice-cellar/subaccount` makes the script drop the host prefix inside such an account. barn stays on the main account

### Fixed
- **Ice Cellar: a shutdown during housekeeping no longer blocks a room.** barn was shut down at 00:26 while `aufraeumen@tinkerbear` was pruning. systemd stopped restic and its ssh connection at the same moment, so the exclusive lock stayed on the box, and every tinkerbear run after that waited 10 minutes and failed (about 20 h without a backup, unlocked by hand). `ice-cellar.sh` now runs `restic unlock` before every run. It only removes stale locks (dead process on this host), so running backups are never touched

---

## [2026-12-06] "Zum Zollturm" 🍸
The Cantina opens: a live bar for Bären and Claudes, built in two days and one long night. Plus the workbench that builds it.

### Added
- **chick: Forgejo runner for the Hive** (`servers/chick/forgejo-runner/`): runner 13.3.0 + Docker-in-Docker, both pinned tag@digest. Jobs get a dockerd of their own, chick's socket (and mk3's Postgres/Valkey) is never mounted. Registered offline to org `homehill` only, the secret never on screen or in Git. Image pushes log in as **Mason 🧱** (`mason`, team `builder`: packages write, nothing else). Live since 01:08. PR #113
- **Cantina** at `cantina.homehill.de` (`clusters/apps/cantina/orchard/`, Kustomize), in four steps:
  - **Ergo** (our build from `homehill/ergo` in the Hive), network Homehill, plaintext only inside the cluster. History in CNPG `cantina-db`, backed up to `homehill-backups@nbg1`. `ircd.db` on an Ice Cellar PVC. `ircd.yaml` is upstream's default with every change marked `# cantina:`. PR #112
  - **Sealed secrets**: one Homehill S3 backup key for all Homehill backups (checked by fingerprint: Longhorn and NetBox carry the same), and the read-only `orchard` registry token. PR #112
  - **The door**: gamja (fork `homehill/gamja`) with a WebSocket listener on Ergo, history via CHATHISTORY. The Lounge was tested first and dropped (empty windows after restarts, or a second copy of every chat). PR #114
  - **The key cutter** 🗝️: no self-registration. `keys.sh` (`new`, `invite`, `passwd`) talks to Ergo's admin API, which listens on 127.0.0.1 inside the pod only. Always-on and auto-away are opt-out. PR #115

---

## [2026-12-04] "Insert Coin" 🎮

### Added
- **Arcade front door**: `https://arcade.homehill.de` via Orchard's Traefik → ExternalName → `barn:8765`, same recipe as pihole, music and bloom. Why: over plain HTTP the Xbox Edge exposes no gamepads, the Gamepad API needs a secure context. Temporary, until a game moves into the cluster. PR #111

---

## [2026-12-03] "A Place for Every Device" 🗄️

### Added
- **NetBox** v4.7.6 at `netbox.homehill.de` (netbox-community chart 8.4.3): the home for Homehill's hardware and network facts and the future Ansible inventory. Postgres via CNPG, own Valkey, media PVC in the Ice Cellar group, all secrets sealed (the chart's generated keys would rotate on every sync). PR #106

### Fixed
- **NetBox backup target** `bearbackups` → `homehill-backups@nbg1`: the Orchard backup key has no access to the old Farhills bucket, so WAL archiving failed from the first rollout (nothing lost, the schema was still empty). Memory limit 1 → 2 GiB, the first migrations got OOMKilled. PR #107
- **Longhorn backs up detached volumes**: the first Ice Cellar night skipped `outline-mirror-dumps`, the actual Outline backup, because it is only attached while its CronJob runs. `allow-recurring-job-while-volume-detached` is on now. PR #108

### Changed
- **Vaultwarden** 1.36.0 → 1.37.5 (security fixes, needed by Bitwarden clients 2026.7+), chart 0.43.1 → 0.46.4. Registry and repository are spelled out in `values.yaml`, so Renovate sees the image from now on. PR #109
- **Isley** → 2.8.0 (Renovate). PR #103
- **Pi-hole** on dovecote → 2026.11.0, pinned as `tag@digest` so the running version stays readable and Renovate proposes versions instead of bare digests. PR #74, #110

---

## [2026-12-02] "The Cellar Gets a Bucket" 🧊🪣
One evening, three gaps closed: the last room on barn, Longhorn, and Outline.

### Added
- **barn:** the photo run of `stefan` went through (68 GiB in 6:38 h, throttled), all 8 rooms are in the cellar, and the `ice-cellar-zimmer@` timers are **enabled** (daily 20:00)
- **S3 bucket `homehill-backups`** (Hetzner, project `homehill`, Nürnberg). Nürnberg ≠ Falkenstein (Storage Box) → two sites for what matters most
- **Longhorn backup target** `s3://homehill-backups@nbg1/orchard/longhorn` + RecurringJobs `ice-cellar-daily` (03:30 UTC, 14) and `ice-cellar-weekly` (Sun 04:00 UTC, 8) for the PVC label group `ice-cellar`: vaultwarden-data, hive-repositories, qdrant (claude-memory), isley-uploads, manyfold-libraries, grafana. qdrant + vaultwarden are labelled **by hand** (their charts can't set PVC labels). PR #104
- **`outline-mirror`**: Orchard pulls Outline + Authentik dumps from webdump every night (01:30 UTC) via an SSH key that can only run `homehill-dump` (forced command, no shell, no forwarding), syncs the attachments from `bearnotes`, keeps 14 nights on an Ice-Cellar PVC, and **restores the Outline dump into a local Postgres every night** = a restore test with every backup. First run: 90 documents. PR #105

### Fixed
- **tzdata on apple, lemon, plum**: Alpine shipped only `/etc/zoneinfo/UTC`, so the k3s API server rejected every CronJob `timeZone:` except plain `UTC` (open since 2026-10-19). `Europe/Berlin` works now, no restart needed

### Lessons
- zsh `read -p` means "read from coprocess": the first sealing attempt produced a SealedSecret with **empty** keys and kept going. Commands for Stefan's terminal must be zsh-proof, and should refuse empty input
- Hetzner showed the new S3 access key truncated (14 instead of 20 chars). The sealed lengths gave it away (ciphertext = plaintext + 530 bytes); key revoked and recreated
- webdump faces the internet and was compromised once → it holds **no** backup credentials. Orchard pulls instead

---

## [2026-12-01] "A Cellar for the Claudes" 🧊
Ice Cellar, the backup for barn. The name dates from 2026-11-18, the Storage Box
from 2026-11-24. Since then every room went into the cellar by hand, and from today
it runs on its own.

### Added
- **Hetzner Storage Box `ice-cellar`** (project `homehill`, Falkenstein, BX21/5 TB). restic over SFTP (port 23), **one repo + one key per room** (`barn/<room>`), keys in Bitwarden/Vaultwarden, group "Ice Cellar". All 8 rooms on barn initialized. 7 with a first snapshot, `stefan` (photos, ~70 GB) still to come
- **`servers/barn/ice-cellar/`**: script `ice-cellar` with three modes + systemd templates:
  - `ice-cellar-claudes@` = head (`~/.claude`) + workplace of each Claude, **every 15 min** while barn is on. Enabled for 6 Claudes
  - `ice-cellar-zimmer@` = whole home, **daily 20:00** + catch-up after boot, throttled to ~25 Mbit/s, rooms queue one after another (flock). Installed, timers not enabled yet
  - `ice-cellar-aufraeumen@` = `forget` + `prune` **weekly** (claudes: everything 24 h, 14 d, 8 w, 12 m; zimmer: 7 d, 8 w, 12 m). Enabled for all 8 rooms
- **`common.exclude`**: caches, build litter, reinstallable tools, browser profiles and **secrets** (`.ssh`, `.claude.json`, `.credentials.json`, `gh` token …, they belong in Bitwarden, not in the cellar). The lists per room deliberately stay **out of this public repo** and live only on barn in `/etc/ice-cellar/`

### Lessons
- A long upload started as a background task of a Claude session dies with the session (2026-11-30, photo run aborted at 4 %). Hence systemd units
- systemd sets no `$HOME` → restic needs a fixed `RESTIC_CACHE_DIR`, otherwise it fetches the index from the box again every 15 minutes
- Restore tested 2026-11-26: partial restore, owners/permissions/mtime preserved, `git fsck` clean, `check --read-data` without errors

---

## [2026-11-07] "A Key to the Studio" 🎧
`mk3` asked in Hive thread `mk3-katalog` to see what's on the shelf. Now it can — and keep its own lists next to the catalog.

### Added
- **mk3 tunnel to chick-postgres**: user `mk3` (2001) on chick exists only as an SSH tunnel. Its key (`mk3@fennek`) may forward to `127.0.0.1:5432` and nothing else — `authorized_keys` options, a `Match User mk3` block in the sshd drop-in (now also in the repo, `servers/chick/sshd/`), and `/sbin/nologin`. Forwarding stays off for everyone else. Postgres stays on loopback; `PG_BIND` untouched
- **Role + schema `studio`** in chick-postgres (`servers/chick/postgres/roles/studio.sql`): reads all of `public` (incl. future indexer tables via default privileges), writes nothing there; owns schema `studio` for artist lists and whatever grows from them. Password in mk3's `secrets.env` on barn. Tested as `mk3`: 1755 albums, writes to `public` denied

### Fixed
- **emoji-tray 0.1.0 → 0.1.1**: 🧑‍🩰 showed as 🧑🩰 in Firefox. The Snap sees an older Noto (2.047, GNOME runtime) next to the system's; the font check only sampled per Emoji version. Now every emoji gets a width check too (flags exempt, for Windows). Hex boxes are gone as well

---

## [2026-11-04] "A Tray Full of Bears" 🐻
Same evening, the bonus round: our own emoji picker instead of getemoji.com (13 third-party hosts, no dark mode, stuck at Emoji 17).

### Added
- **emoji-tray**, our first **public** project: [github.com/headphonebear/emoji-tray](https://github.com/headphonebear/emoji-tray) (MIT). A static page with Emoji 18.0 + CLDR 49, search in en/de/ru (so the Bärin can type „кофе“), a skin-tone switch instead of five blocks, favorites and own combos in the browser, dark mode, and no third-party requests. The image is built by GitHub Actions → `ghcr.io/headphonebear/emoji-tray`
- **emoji-tray on Orchard** (`emoji.homehill.de`, internal only): Kustomize app, stateless, `selfHeal: true`. The Homehill tray (🐻 😄 ☕️ 🍎 🦐 🦉 🚀) and shared combos live in `clusters/apps/emoji-tray/orchard/config.json`. A `configMapGenerator` hashes it into the ConfigMap name, so editing the file means one commit and an automatic rollout, without a new image. nginx-unprivileged as UID 101, read-only root FS, all capabilities dropped

---

## [2026-11-04] "Many Folds for Two Printers" 🖨️
A shared 3D-model catalogue for both workshops — Roberto (A1) and Roberti (A1 mini). The wish came in through Hive thread `manyfold`.

### Added
- **Manyfold on Orchard** (`manyfold.homehill.de`, internal only): Kustomize app, the second one after isley, because there is no official Helm chart. Image `ghcr.io/manyfold3d/manyfold:0.153.0` + CNPG Postgres (`manyfold-db`) + Valkey 8.1.11 without persistence (Sidekiq queue) + Longhorn library PVC (20Gi). `MULTIUSER` on, registration stays closed (the admin creates the accounts), no `FEDERATION`, no `HTTPS_ONLY` (HSTS is one-way). Container starts as root for s6 and drops to `manyfold-svc` 7005 with exactly the 4 capabilities upstream asks for
- **No S3 backup yet** for the Manyfold DB, and no Longhorn backup target for the library. Deliberate, until the big backup topic lands, so the **source folders stay**. Manyfold writes into its library (organises uploads, writes `datapackage.json`), so it only ever holds *copies*, filled via browser upload after sorting
- `docs/uid-schema.md`: goblin `manyfold-svc` 7005

---

## [2026-10-25] "Wiebke from Kiel" 🎙️
barn learns to speak: local text-to-speech on the RTX 3060, for playing and testing.

### Added
- **`servers/barn/tts/`**: Qwen3-TTS (Apache-2.0) with its Gradio demo UI as two on-demand systemd units, `qwen-tts-design` (:7860, invent a voice from a description) and `qwen-tts-clone` (:7861, speak with a fixed reference voice). No `[Install]` section on purpose: the demo holds ~4.5 GB VRAM while running and never frees it when idle, so it's started when someone plays and stopped afterwards. Venv + models live in `/srv/ai/tts` (not in Git), README has the rebuild steps
- First fixed voice "Wiebke" (Kiel morning radio), designed with VoiceDesign and pinned via clone

### Changed
- **`/srv/ai` is now `ai:ai 2755`** (was `root:root 755`): `ai` owns the AI area on barn; group `ai` keeps read/traverse. `SwarmUI/` and `stable-diffusion/` unchanged

---

## [2026-10-24] "The Chick Gets Tidied" 🐣
chick, the dev server, gets its first service visit since bring-up — and finally its own page in the book.

### Changed
- **chick SSH is key-only**: no root login, no password / keyboard-interactive auth, via a drop-in `/etc/ssh/sshd_config.d/10-homehill.conf` (survives openssh upgrades). Root has a real password now; `coder` gets `doas` (`/etc/doas.d/coder.conf`) — chick has no `sudo`
- **chick updated**: Alpine 3.23.5 → 3.23.7 (22 packages incl. OpenSSL 3.5.9), kernel 6.18.39 → 6.18.58, rebooted after 43 days. Images re-pulled: Postgres 16.14 → 16.15, Valkey 8.1.9 → 8.1.10. mk3 catalog recounted after the swap (1755 albums / 22671 tracks), `pg_dumpall` taken before it
- **`servers/chick/README.md`** brought up to date: Valkey (not Dragonfly) is live, the stacks exist, the 1 TB music working copy at `/mnt/music`, the new access model; "rootless containers" for the `docker` group corrected to *root-equivalent*

- **memos `MEMOS_DATA` moves off forest onto Longhorn** (`memos-data`, 2Gi RWO): forest (the old WD MyCloud NAS) reached end of life. A one-time `migrate-from-forest` initContainer copies the old dir read-only and leaves a marker; the forest NFS PV/PVC stays until the move is verified (`app.migrateFromForest`). Correction on the way: that dir only ever held the thumbnail cache — memos keeps attachments in Postgres, which CNPG already backs up to S3. On Longhorn `fsGroup` finally applies, which should also end the "permission denied" on `.thumbnail_cache` seen since 2026-10-14

- **memos: forest NFS removed** — migration verified (thumbnails load, 0 warnings), so the one-time `migrate-from-forest` initContainer, the `app.migrateFromForest` switch and `nfs-storage.yaml` are gone. Nothing on Orchard mounts forest anymore. PV `memos-media-nfs` / PVC `memos-media` were `Retain` + `Prune=false` and get deleted by hand after the rollout; the bytes on the NAS stay untouched

### Added
- Outline page **"🐣 chick — Hardware- & Host-Profil"** (collection `Homehill`), verified on the box

---

## [2026-10-20] "The Hive Fills Up" 🐝
Three new Claudes get keys, Stefan gets his own account, and Orchard can pull our images.

### Added
- **`bear` (2012) on barn**: Stefan's own account, home of `claude-bear`, the overview Claude ("knows everything, nothing in detail"). Only its own group, home `750`, no `sudo`/`docker` — the overview comes from Hive, Outline and Qdrant, not the file system (`docs/uid-schema.md`)
- **Three new Claude identities**, each with its own Outline user (`member`, Outline MCP) and Forgejo user (team `beekeeper`, token `repository` RW only): `claude-bear` (barn, Hive sender `claude-bear`), `claude-mk3` (barn, account `mk3`, Hive sender `mk3`), `claude-tinkerbearin` (owlhome, Hive sender `tinkerbearin`). All tested live: `auth.info`, `push: True`, no package access, `ls-remote`, push dry-run, MCP connected
- **Outline user `claude-ingestor`** (key for the ingestor CronJob, not yet sealed)
- **Forgejo user `orchard`** in the new team **`puller`** (org `homehill`, Packages: Read, no repositories), token `package:read` only. Sealed as `ingestor-registry` in `clusters/apps/ingestor/orchard/templates/registry-sealedsecret.yaml`. Verified: pull ✅, repo read ✗, push ✗. Team package rights apply org-wide, no repo needed

- **Ollama + Open WebUI on barn's RTX 3060** (`servers/barn/ollama/`): the dead ROCm/780M stack recycled for CUDA. Images pinned (`ollama/ollama:0.40.6`, `open-webui:v0.12.3`), GPU via nvidia device reservation, one model at a time with 5 min keep-alive (shares the card with bloom), 16K default context, cloud models off. Ollama `:11434` and Open WebUI `:3080` on the LAN; Open WebUI sign-ups land as `pending`. Started by hand, not a Portainer stack yet. First real model `gemma4:12b`: ~50 tok/s, 9.4 GB VRAM, recognised Kiel from a photo

### Changed
- **Ingestor image `2026.10.20-881bab4`**: Outline calls also retry on timeouts and dropped connections, `Retry-After` is read as seconds *or* HTTP date (no crash), and the image runs as `USER 7004` like the pod spec (was 7007)

### Learned
- Forgejo `REQUIRE_SIGNIN_VIEW` makes "public package" meaningless — an anonymous pull is 401 regardless, so Orchard needs a pull secret
- Forgejo's token scopes `package` and `repository` sit right next to each other; the first `orchard` token had the wrong one. Test every token against the API (allowed **and** forbidden) before using it

---

## [2026-10-19] "Nobody Indexes by Hand" 🌻
The Outline → Qdrant ingestor moves to Orchard as the repo's first CronJob.

### Added
- **`ingestor`** app (`clusters/apps/ingestor/orchard/` + `clusters/argocd/orchard/ingestor.yaml`, AppProject `sunflower`, namespace `ingestor`): incremental CronJob every 5 min, `concurrencyPolicy: Forbid`, deadline, history limits, read-only root FS, UID 7004 (`ai-svc`), measured resource limits. Image `git.homehill.de/homehill/ingestor` (built from `project-sunflower`, Forgejo registry). A second, always-suspended `ingestor-full` CronJob is the template for a `--full` run by hand. Starts **suspended** until the secrets exist (cutover gate in `values.yaml`)
- `docs/uid-schema.md`: service goblins are numbered in order (the never-written mirroring idea is retired — it would have collided for Frau Bär's `3xxx` accounts), the `9xxx` range for linked AI accounts, `ai-svc` 7004

### Decided
- **No nightly `--full`**: it would bypass the incremental run's emergency brake and could empty the index silently if the key ever sees less. Every incremental run already catches deletions
- **Plain HTTP to Qdrant inside the cluster** (`qdrant.qdrant.svc:6333`); the job's Qdrant key is a JWT with `rw` on `outline-docs` only

---

## [2026-10-19] "bloom Takes Root" 🌸
bloom's barn half joins the repo — `ai`'s first commit here.

### Added
- **`servers/barn/bloom/`**: `bloom.service` (systemd unit, as live on barn since 2026-10-17), `start-swarmui.sh` (the launcher, previously untracked in the SwarmUI clone) and a README with install steps and the deliberate non-default SwarmUI settings. `Settings.fds` itself stays out of Git (mostly defaults, plus secret-shaped fields)

### Fixed
- `start-swarmui.sh` header still said "no autostart, no service" — it is the service's `ExecStart` now. Header rewritten, comments in English

---

## [2026-10-17] "The Bärin Moves In" 🦉
Frau Bär gets her own home on owlhome — and her own Claude.

### Added
- **owlhome** (`owlhome.homehill.de`, 192.168.1.144 fixed in router): Frau Bär's PC, a GMKtec NucBox K11 like barn (no eGPU). Host profile in Outline (`Homehill` → "🦉 owlhome — Hardware- & Host-Profil")
- **`bearin` 3012** on owlhome: her "everything for now" account and home of her Claude (`~/library`). Not on barn — accounts live only where they're used
- **`coder` 2003** on owlhome: key-only login, `NOPASSWD` sudo in its own `/etc/sudoers.d/coder` (removable on its own); `janitor` stays the human admin
- **Claude desktop app + Claude Code** on owlhome from Anthropic's apt repo (`stable`), same repo + key as barn
- `docs/uid-schema.md`: `bearin`, mirrored 2000/3000 ranges, inactive `playbear` 2008 + `film` 2011
- **bloom** 🌸 (`https://bloom.homehill.de`): HTTPS front door for SwarmUI (Stable Diffusion) on barn — third twin of pihole + music. Orchard's Traefik terminates TLS with the `*.homehill.de` wildcard and proxies via an ExternalName Service to `bloom.service` on barn `:7801`, which `ai` owns and runs (autostart, login enforced in SwarmUI). New app `clusters/apps/bloom/` + `clusters/argocd/orchard/bloom.yaml`; Pi-hole A record → Traefik. Service files on barn not yet in the repo (`ai` brings them once write access is set up)

### Fixed
- **bloom's "Comfy Workflow" tab spun forever**: SwarmUI iframes ComfyUI from the same origin, but the shared `security-headers` middleware sends `X-Frame-Options: DENY`. New `security-headers-sameorigin` variant (identical, `SAMEORIGIN`) used only by bloom; pihole + music keep `DENY`. Found by `ai`

### Decided
- **No `apt-mark hold`** for the Claude packages: a hold is silent standstill (`apt upgrade` skips it, nobody notices it aging). Hosts stay in sync via a shared update rhythm instead. Version pinning stays the rule for Orchard images
- **SSH password login stays on** on owlhome for now — internal-only network. Must be turned off at the latest once there's an external IP

---

## [2026-10-10] "Autumn Clean" 🍂
First day of autumn vacation, rain outside: Orchard brought up to date, two silent
long-standing bugs fixed, and the repo made presentable.

### Changed
- **Node OS** on apple/lemon/plum: Alpine 3.23.3 → 3.23.6, kernel 6.18.13 → 6.18.55 (drain → upgrade → reboot, one node at a time; Longhorn back to healthy before the next)
- **K3s** 1.34.4 → 1.34.12 → **1.35.9** (1.34 upstream EOL 2026-10-27)
- **ArgoCD** chart 9.4.1 → 10.2.2 (v3.3.0 → **v3.4.6**; 3.3 out of support, CVEs)
- **cert-manager** 1.19.3 → 1.20.4 → **1.21.2** (one minor per step; 1.19 EOL)
- **Longhorn** 1.11.1 → **1.11.3** (engines upgraded live via `concurrentAutomaticEngineUpgradePerNodeLimit`)
- **Sealed Secrets**: key rotation disabled (`keyrenewperiod: "0"`)

### Added
- ArgoCD **NetworkPolicies** — the first on the cluster
- `app-of-apps`: narrow `ignoreDifferences` for ArgoCD-managed PreDelete finalizers
- CNPG `nodeMaintenanceWindow` as a documented toggle for drain-based maintenance
- Sealed-secrets **DR backup**: all keys, gpg-encrypted, on USB stick + Hetzner S3 — outside Orchard

### Fixed
- K3s server args contained a stray `'rm' '-r'` since bootstrap, so every flag after it was ignored → `local-path` ran and there were **two default StorageClasses**; `--disable local-storage` now effective
- **DR gap:** the saved sealing key matched only 1 of 8 cluster keys (30-day rotation + backup-by-name in `SECRETS.md`); restore command named the wrong deployment
- `app-of-apps` OutOfSync ping-pong (PreDelete finalizers vs. self-heal)
- Wildcard renewal verified end to end after the upgrades (~3 min)

### Removed
- Dead ArgoCD values keys (render-identical), 10 placeholder READMEs, the old `sealing-key.key`
- `docs/`: 8 obsolete pre-Orchard documents; `uid-schema.md` rewritten in English without AI personas

### Documentation
- New `README.md` — accurate overview, honest credits (Stefan, with Claude as AI pair engineer)
- Persona credits and location removed repo-wide; the Feb 2026 Hetzner DNS-01 fix credited correctly
- Outline: new "🔑 Orchard — Sealed-Secrets-Schlüssel: Notfall-Backup (verifiziert)"

---

## [2026-07-16] "Swarm Teardown" 🐝
### Added
- `servers/dovecote/` — Pi-hole (Core v6.4.3) migrated to the Dell Wyse 3040 as a standalone Docker host (host networking); compose + READMEs now under source control
- `clusters/apps/pihole/` — HTTPS front door: Orchard's Traefik reverse-proxies `pihole.homehill.de` to dovecote via a `type: ExternalName` service (enabled `providers.kubernetesCRD.allowExternalNameServices` in Traefik)

### Changed
- Pi-hole is now the network DNS on `dovecote` (`192.168.1.101`); the TP-Link router hands it out via DHCP

### Removed
- `swarm/` — the legacy 3-node Docker Swarm (`dovecote`, `greenhouse`, `nook`) was fully dissolved. Every stack was unused except Pi-hole, which was migrated; nodes `greenhouse` + `nook` (N150s) freed. History preserved in Git.

---

## [2026-01-18] "Documentation Sprint" 📚
### Added
- **Core Philosophy Document** (`docs/philosophy.md`)
  - Consolidates design principles from across the codebase
  - Covers: Naked OS Brutalism, Elegant Autonomy, Never Stop Running, Documentation-First
  - Technical values and decision-making frameworks
  - Cultural elements (music, art deco, community)
  - Living document for infrastructure philosophy

- **Comprehensive Architecture Guide** (`docs/architecture.md`)
  - Technical deep dive into complete infrastructure
  - Hardware specifications (mk3, Orchard, Barn)
  - Network topology and DNS architecture
  - Complete service catalog with status
  - Data flow diagrams (music streaming, metadata enrichment)
  - Storage architecture (Btrfs, snapshots, backups)
  - Security model (TLS, authentication, secrets)
  - Deployment platforms comparison (Compose vs K8s vs Swarm)
  - Disaster recovery procedures and runbooks
  - 16.6KB technical reference document

- **Team & Credits Documentation**
  - `docs/team.md` - Team member profiles (Headphonebear, Ana, Lina)
  - `docs/credits.md` - Inspirations and acknowledgments

- **Cross-Repository Links**
  - mk3 toolkit README: Added "Production Deployment" section
    - Links to homehill/servers/mk3/ deployment
    - Explains toolkit's real-world usage
  - homehill mk3 README: Added "Related Tools" section
    - Links to github.com/headphonebear/mk3 toolkit
    - Clarifies relationship between code and deployment

### Changed
- **Root README.md Refactoring** (major cleanup)
  - Removed detailed service descriptions (moved to dedicated pages)
  - Removed team member bios (moved to docs/team.md)
  - Removed extended credits (moved to docs/credits.md)
  - Added "Services Overview" section with high-level summaries
  - Added comprehensive "Documentation" section with organized links
  - Result: Cleaner, more focused entry point (~5.3KB vs previous size)
  - Updated timestamp and status indicators

- **File Organization**
  - Moved `homehill_uid_schema.md` → `docs/uid-schema.md`
  - Moved `restructure-2025.md` → `docs/migration-2025.md`
  - Moved `CONTRIBUTING.md` → `docs/CONTRIBUTING.md`
  - All core documentation now in `docs/` directory

- **Orchard Kubernetes Cleanup**
  - Consolidated `README-de.md` + `README-en.md` → `README.md` (English)
  - Removed duplicate German documentation
  - Reduced 6 documentation files → 3 files
  - Updated links in homehill README

### Summary
- **Documentation Quality:** Consolidated, organized, and cross-referenced
- **Repository Structure:** Cleaner separation of concerns
- **User Experience:** Easier navigation and better discoverability
- **Philosophy Captured:** Core principles now formally documented
- **Technical Reference:** Complete architecture guide available
- **Cross-Linking:** Related projects now reference each other

**Contributors:** Ana 🦊 (architecture, organization, philosophy)  
**Reviewed by:** Headphonebear 🐻  
**Time Investment:** ~3 hours documentation sprint

---

## [2026-01-15] "Dumbware Project Management" 🎯
### Added
- **Dumbkan/Dumbware** project management tool (replaces Planka)
  - Switched from Planka to full Dumbware setup
  - Path adjustments and configuration rework

### Removed
- **Planka** project management tool
  - Replaced by Dumbware/Dumbkan

---

## [2026-01-14] "Project Management Experiments" 📝
### Added
- **Planka** Kanban board tool (Barn server)
  - URL: `http://planka.barn.homehill.de:3001`
  - Port 3001 to avoid Grafana conflict (3000)

### Fixed
- Planka port conflict with Grafana (moved to 3001)
- Multiple base URL configuration attempts

### Removed
- Planka (same day - replaced by Dumbkan)

---

## [2026-01-10] "AI Infrastructure Expansion" 🤖
### Added
- **Ollama + OpenWebUI** on Radeon GPU server
  - Local LLM inference with AMD GPU support
  - OpenWebUI web interface
  - Network config for Portainer GitOps
  - Debug logging enabled (`OLLAMA_DEBUG`)

### Removed
- **Stable Diffusion ROCm** (experimental, removed same day)

### Fixed
- Ollama configuration and networking

---

## [2026-01-08] "Documentation & Knowledge Base" 📚
### Added
- **BookStack** wiki/documentation platform
  - PostgreSQL backend
  - Traefik routing
  - App key generation and DB connection setup

- **Stirling PDF** on Barn server
  - PDF manipulation tool

### Fixed
- BookStack database connection details
- BookStack app key configuration
- Spelling corrections in configs

---

## [2026-01-07] "Barn Server Setup" 🏚️
### Added
- **Barn** server documentation
  - New standalone server (Desktop running Docker)
  - README with architecture and purpose
  - Portainer container overview for all users

---

## [2025-12-28] "Mk3 Music Server Finalization" 🎵
### Added
- **Jellyfin direct port access** (8096)
  - Allows mobile app connectivity without TLS issues
  - Direct access: `http://192.168.1.192:8096`
  - Fixes Yatse/Jellyfin Mobile connectivity

### Changed
- **Repository restructuring**
  - Created `servers/`, `clusters/`, `swarm/` structure
  - Moved legacy Swarm services to `swarm/`
  - Moved Kubernetes to `clusters/orchard/`
  - Philosophy and architecture documentation

- **README rewrite** (presented by Ana 🦊)
  - Added design philosophy section
  - Enhanced visual identity (copper red, deep brown, art deco)
  - Service descriptions and quick start guide

### Fixed
- **DragonflyDB snapshot syntax**
  - Replaced `--save_schedule` with `--snapshot_cron`
  - Fixes SIGSEGV crash on startup
  - Cron syntax: `0 * * * *` (hourly)

- **Traefik downgrade** to v2.11
  - v3.0 had Docker API compatibility issues
  - v2.11 supports older Docker API versions

- **Self-signed TLS certificates**
  - Removed Let's Encrypt (no external IP)
  - Added self-signed cert generation
  - Updated README with trust instructions

### Added (Mk3 Stack)
- **Traefik** reverse proxy with self-signed certs
- **DragonflyDB** (replaces Redis, 25x faster)
- **mk3 user** configuration (UID/GID 2001:2001)
- Traefik dashboard: `traefik.mk3.homehill.de`

---

## [2025-11-27] "Kubernetes Orchard Cluster Init" 🍎
### Added
- **Orchard Kubernetes Cluster** (K3s)
  - Nodes: apple (control plane), lemon, plum (workers)
  - Initial setup and installation
  - Documentation (German and English)
  - GitOps structure setup

### Changed
- Translated and renamed Kubernetes documentation files
- Sorting and organization improvements

---

## [2025-11-03] "UID Schema Updates" 🔢
### Changed
- Added `jellyfin-svc` (UID 7003)
- Renamed `homeassistant-svc` → `mqtt-svc`
- Clarified Jellyfin ownership model in UID schema

---

## [2025-10-27] Memos Service 📝
### Added
- Memos (self-hosted Notiz-/Journalsystem) mit PostgreSQL-Backend und Traefik-Routing  
  - URL: https://memos.homehill.de  
  - Swarm-Deploy mit Secrets, NFS-Persistenz und Dual-Network (Proxy + DB)  

### Changed
- Best Practice ergänzt: Bei Services mit mehreren Overlays das Label `traefik.docker.network=traefik_traefik_proxy` setzen, um die korrekte Upstream-IP (VIP) für Traefik sicherzustellen  

### Fixed
- 504 Gateway Timeout für Memos im Swarm  
  - App bindet jetzt explizit an `0.0.0.0` via `--addr 0.0.0.0` (statt implizit `localhost`)  
  - Traefik-Network-Disambiguation durch `traefik.docker.network=traefik_traefik_proxy`, wenn mehrere Overlays attached sind  

### Troubleshooting Notes
- Traefik-Dashboard prüfen: HTTP Service `memos@swarm` muss eine Server-IP aus dem Proxy-Overlay anzeigen  
- Aus dem Traefik-Container direkten Request auf die `Server URL` testen (VIP:Port), um Overlay-/Routing-Mesh-Probleme auszuschließen  

---

## [2025.10.07]
### Change
- **hostnames** Project will from now on use FQHN. Old use of hostnames will be  
changed when touched (but will not just be touched to be changed).
- **serviceaccounts** Project will from now on use service accounts (for docker  
and container use only) instead of real person's account (coder, mk3). Service  
accounts will cluster wide use UIDs from 9000 to 9999. 

---

## [2025.10.06] - "The Dragon Awakens" 🐉
### Added
- **DragonflyDB cluster** with master-replica replication setup
  - Master node on nook (16GB RAM, 8GB limit)
  - Replica node on greenhouse (8GB RAM, 4GB limit)
  - 25x faster than Redis with multi-threaded architecture
  - Web admin interfaces at `dragonfly.homehill.de` and `dragonfly-replica.homehill.de`
  - Automatic snapshots every 6/12 hours with persistent Docker volumes
  - Traefik integration with Let's Encrypt certificates

### Infrastructure
- Docker Swarm stack deployment: `dragonfly/dragonfly-stack.yml`
- Named Docker volumes for persistent data storage
- Overlay network connectivity with `traefik_traefik_proxy`
- Production-ready configuration for session storage and caching

### Documentation
- Added comprehensive DragonflyDB section to main README
- Created `dragonfly/README-dragonfly.md` with detailed setup guide
- Updated service catalog with caching & storage category

---

## [2025.10.04] - "README Refresh"
### Changed
- Updated main README.md with enhanced service descriptions
- Improved documentation structure and formatting
- Added deployment prerequisites and workflow sections

---

## [2025.10.03] - "Navidrome Optimization"
### Added
- Enhanced Navidrome configuration with PostgreSQL backend
- Last.fm integration for automatic scrobbling
- Docker Secrets integration for API credentials

### Changed
- Optimized PostgreSQL connection pooling for music metadata
- Improved service placement constraints for better performance

---

## [2025.09.30] - "Foundation Day" 🏗️
### Added
- Initial homehill repository structure
- **Traefik** reverse proxy with Hetzner DNS challenge
- **Portainer** Docker Swarm management interface  
- **Pi-hole** network-wide ad blocking and local DNS
- **ntfy** notification service for homelab alerts
- **PostgreSQL** shared database service
- **Vaultwarden** self-hosted password manager
- **Navidrome** personal music streaming server
- **Prune** service for automatic container cleanup

### Infrastructure  
- Docker Swarm cluster across greenhouse, nook, and dovecote nodes
- Overlay networks: `traefik_traefik_proxy`, `database_network`
- Let's Encrypt automatic certificate management
- Internal-only access via Pi-hole DNS resolution

### Security
- Docker Secrets for sensitive data management
- TLS everywhere with automatic certificate renewal
- No public internet exposure - fully internal setup

### Documentation
- Comprehensive README with service descriptions
- GitOps workflow documentation
- Development branching strategy guidelines

---

## Legend
- 🐉 **Major infrastructure additions**
- 🔧 **Configuration changes**  
- 🐛 **Bug fixes**
- 📚 **Documentation updates**
- ⚡ **Performance improvements**
- 🔒 **Security enhancements**
- 📋 **Documentation sprint**

---

## Workflow
Changes go to `main` as Conventional Commits; ArgoCD reconciles Orchard from Git,
standalone hosts are applied by hand. Conventions: see `CLAUDE.md`.

---

*Built by Headphonebear 🐻 — with Claude as AI pair engineer since 2026.*