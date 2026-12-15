# Barn 🌾

**Barn** is Bear's primary development desktop (GMKTec K11) running Ubuntu 25.10.
Named after the warm, spacious red barns where you can tinker, blast music, and cozy up in corners.

## Hardware Specs

- **CPU**: AMD Ryzen (with Radeon 780M iGPU, 16GB VRAM allocated)
- **RAM**: 64 GB
- **Storage**:
  - 1 TB NVMe (factory, Windows)
  - 2 TB NVMe (Lexar, Ubuntu installation)
- **GPU**: Radeon 780M (iGPU) + future RTX 3060 (eGPU via Minisforum dock)

## Partition Layout

- `/` (46 GB) – System root
- `/home` (916 GB) – User data, projects, code
- `/srv` (914 GB) – Services, Docker volumes, databases
- `/boot/efi` (1.1 GB) – EFI boot partition

## User Schema

Barn follows the Homehill UID/GID schema (2001-2010):

- `coder` (UID 2003) – Primary development user
- `mk3`, `officer`, `headphonebear`, `sounds`, etc. – Themed accounts for different roles

See `homehill/docs/homehill_uid_schema.md` for full details.

## Backup 🧊

Every room on barn is backed up by **Ice Cellar** (restic → Hetzner Storage Box):
the Claudes every 15 minutes, whole homes daily (throttled). Details, restore
and how to add new rooms: [`ice-cellar/README.md`](ice-cellar/README.md).

barn also fetches mk3's database from chick once a day, so it lands in the mk3
room: [`studio-dump/README.md`](studio-dump/README.md).

## Docker Services

Each service runs via Docker Compose from its own subdirectory here.

**No Portainer, no GitOps on barn** (since 2026-12-15). barn is a workstation,
not a server. GitOps has one home: ArgoCD on Orchard. A second mechanism here
redeployed barn's stacks on *every* commit to `main` and nobody used its UI.

### Currently Running

- **Ollama + Open WebUI** – local LLMs on the RTX 3060 ([`ollama/`](ollama/README.md))
- **Stirling-PDF** – PDF toolkit ([`stirling-pdf/`](stirling-pdf/)), moving to Orchard

### Planned Services

- **Dozzle** – Real-time Docker log viewer
- **n8n** – Workflow automation engine

## How to Deploy Services

Each service lives in its own subdirectory with a `docker-compose.yaml`:

```bash
cd ~/projects/homehill/servers/barn/<service-name>
docker compose up -d
```

## To stop a service:
```bash
docker compose down
```
### Philosophy

Barn is the local experimentation and development hub for Homehill:

- **JetBrains IDEs** PyCharm, GoLand, WebStorm, DataGrip, DataSpell, RustRover for serious coding

- **Docker-based services** for local testing before deploying to Orchard (K3s cluster)

- **AI experimentation playground** - Ollama, Stable Diffusion using 780M iGPU (and later RTX 3060 eGPU)

Barn bridges the gap between personal workflow (coding, learning, experimenting) and production infrastructure (Orchard, Mk3, Dovecote).

Maintainer: Bear 🐻  
Established: January 2026  
Status: Active development 🚀  

