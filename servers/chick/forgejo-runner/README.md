# Forgejo Runner on chick 🐥🔧

The **workbench of the Hive** (`git.homehill.de`): Forgejo Actions keeps the
job list, this runner does the work. It runs on chick next to mk3's databases,
but with a Docker daemon of its own (Docker-in-Docker, 🪆), so jobs never see
chick's containers.

First customer: our own build of [Ergo](https://github.com/ergochat/ergo), the
IRC server for the Cantina **"Zum Zollturm"** 🏰 — built here, pushed to the
Hive's container registry, pulled by Orchard.

| | |
|---|---|
| Runner | `data.forgejo.org/forgejo/runner:13.3.0` (pinned by digest) |
| Docker for jobs | `docker:29.10.1-dind` (privileged, own volume, port not published) |
| Registered as | `chick`, scope org **`homehill`** — only our own repos can use it |
| Labels | `docker` (Debian + Node 24) · `docker-cli` (Alpine + docker CLI/buildx/git) |
| Capacity | 1 job at a time, 1 h timeout |
| Hive | Forgejo 15.0.12 (LTS) |

The *why* behind each setting is in [`docker-compose.yaml`](docker-compose.yaml)
and [`config.yml`](config.yml).

## How it is wired

```
                       chick
 ┌────────────────────────────────────────────────────────┐
 │  chick-runner ──tcp://dind:2375──▶ chick-runner-dind    │
 │   (polls the Hive,                  (own dockerd,       │
 │    token from ./data)                privileged)        │
 │                                       │                 │
 │                                       ▼                 │
 │                          job containers, network: host  │
 │                          → DOCKER_HOST=127.0.0.1:2375   │
 │                                                         │
 │  chick's own Docker: chick-postgres, chick-valkey  ✗    │
 │  (no socket is mounted anywhere above)                  │
 └────────────────────────────────────────────────────────┘
```

## Setup

Same deploy model as the other chick stacks: copy this folder to
`~/stacks/forgejo-runner/` on chick and start it there. There is no `.env` —
nothing in this stack is a per-host knob.

### 1. The data directory

The runner image runs as uid/gid **1000** with `HOME=/data`; `./data` holds its
state, the actions cache and the token file. chick has no user 1000, so the
token is readable by root and the runner only.

```bash
cd ~/stacks/forgejo-runner
doas install -d -m 700 -o 1000 -g 1000 data
```

### 2. The shared secret (created on chick, never displayed)

The runner and the Hive share one 40-character hex secret. It is generated
**on chick, straight into the file** — nobody types it, nothing prints it.

```bash
doas sh -c 'umask 077; openssl rand -hex 20 | tr -d "\n" > /home/coder/stacks/forgejo-runner/data/runner-token \
  && chown 1000:1000 /home/coder/stacks/forgejo-runner/data/runner-token'
```

WHY `tr -d "\n"`: the registration (step 3) reads the secret byte for byte,
trims nothing and insists on exactly 40 characters — the newline `openssl`
appends would make it 41 and the registration fails (verified for 15.0.12 in
Forgejo's `cmd/forgejo/actions.go`: `--secret-file` and `--secret-stdin` both
take the raw bytes).

### 3. Offline registration in the Hive (run from barn)

Forgejo's
[offline registration](https://forgejo.org/docs/latest/admin/actions/registration/):
the secret travels from chick's file through a pipe into the Forgejo CLI inside
the Hive pod. It never appears on screen, in a shell history or in a process
list (read from a file, not passed as `--secret <value>`).

```bash
ssh chick 'doas cat /home/coder/stacks/forgejo-runner/data/runner-token' \
  | kubectl -n hive exec -i deploy/hive-forgejo -c forgejo -- \
      forgejo forgejo-cli actions register --name chick --scope homehill --secret-file /dev/stdin
```

WHY `--secret-file /dev/stdin` and not `--secret-stdin`: in Forgejo 15.0.12
`--secret-stdin` is parsed as a flag that *wants a value* ("flag needs an
argument") — newer source treats it as a switch. Reading the pipe through
`/dev/stdin` as a file works on both and needs no version check.

It prints the runner's **UUID**. That goes into `config.yml`
(`server.connections.hive.uuid`) and is committed — the UUID is an identifier,
not the secret (see the comment there).

The command is **idempotent**: running it again with the same secret changes
nothing, with a new secret it rotates (below).

### 4. Start

```bash
cd ~/stacks/forgejo-runner && docker compose up -d
docker logs chick-runner     # "declared successfully" with both labels
```

In the Hive: **homehill → Settings → Actions → Runners** shows `chick` as idle.

## Rotating the secret

Repeat steps 2 and 3 (new secret, same `--name`), then
`docker compose restart runner`. The UUID changes with the secret — update
`config.yml` and commit.

## Pushing images: Mason 🧱

The automatic token every job gets can read and write the repository, but in
Forgejo 15 it **cannot push packages**. Image pushes therefore log in as
**Mason**, a Forgejo user whose only right is writing packages — the mirror
image of `orchard`, which pulls on the cluster side:

| | pushes (chick) | pulls (Orchard) |
|---|---|---|
| Forgejo user | `mason` | `orchard` |
| Team in `homehill` | `builder` — Packages: **Write**, everything else no access, no repos | `puller` — Packages: **Read**, same otherwise |
| Token scope | `write:package` | `read:package` |
| Lives in | org Actions secret **`MASON_TOKEN`** (+ Vaultwarden) | SealedSecret per app (+ Vaultwarden) |

Set up 2026-12-06. `mason` was created with `forgejo admin user create
--random-password` and the password was thrown away unseen — nobody logs in as
Mason, it only ever authenticates with its token.

**Issuing / rotating Mason's token** (by the Bär, from barn — the token is
printed once, straight into his hands):

```bash
kubectl -n hive exec deploy/hive-forgejo -c forgejo -- \
  forgejo admin user generate-access-token --username mason \
    --token-name zollturm-build --scopes write:package --raw
```

WHY `--scopes` is not optional here: the command's default is `all`.

Then **homehill → Settings → Actions → Secrets → Add secret**, name
`MASON_TOKEN`, and the same value into Vaultwarden. Rotating = a new
`--token-name`, update the secret, delete the old token as admin in
**Site administration → User accounts → mason**.

In a workflow:

```yaml
- run: echo "${{ secrets.MASON_TOKEN }}" | docker login git.homehill.de -u mason --password-stdin
```

## Updates

Renovate watches the two images in `docker-compose.yaml` (default
docker-compose manager) and the job images in `config.yml` (a regex manager in
[`renovate.json5`](../../../renovate.json5)). Both arrive as PRs with the
`host-deploy` label: **merging does not deploy** — on chick,
`docker compose pull && docker compose up -d`.

Job images are pinned by digest because the runner never re-pulls an image it
already has: without the digest, `node:24` would stay whatever it was on the
first job, forever.

## Reset

`docker compose down -v` throws away dind's images and build cache (safe — it
is a cache). `./data` keeps the token and the runner state; delete it only
together with a new registration.
