# 🏡 Homehill

**Homehill** is my homelab, kept as code: a small K3s cluster run strictly via
GitOps, plus a handful of standalone hosts running Docker Compose. Everything
here is declarative configuration — Kubernetes manifests, Helm values, Compose
files — applied to real machines at home. There is no application code to build;
"working" means the manifests are valid and the cluster agrees with Git.

Everything is internal-only: no port forwarding, services live under
`*.homehill.de` behind a local Pi-hole, with a Let's Encrypt wildcard certificate.

---

## 🗂️ What's in here

```
homehill/
├── clusters/        # 🍎 Orchard — the K3s cluster (the active focus)
│   ├── argocd/      #    one ArgoCD Application per app (+ the app-of-apps root)
│   ├── apps/        #    one folder per app: a local Helm umbrella chart or Kustomize
│   └── docs/        #    secrets workflow, troubleshooting, bootstrap
├── servers/         # Standalone hosts, Docker Compose, applied by hand
│   ├── barn/        #    🌾 workstation + Docker host
│   ├── belfry/      #    🔔 music server
│   ├── chick/       #    🐣 development server
│   └── dovecote/    #    🕊️ Pi-hole DNS
├── docs/            # Repo-wide: UID/GID schema for users and services
├── CHANGELOG.md     # What changed, and why
└── CLAUDE.md        # Working conventions for AI-assisted sessions
```

---

## 🍎 Orchard — the cluster

Three nodes on **Alpine Linux** running **K3s**: `apple` (control plane),
`lemon` and `plum`.

**How it's run.** Git is the source of truth. An ArgoCD *app-of-apps* watches
[`clusters/argocd/orchard/`](clusters/argocd/orchard/) and deploys every
`Application` it finds there. Each app is a small folder under
[`clusters/apps/`](clusters/apps/): usually an umbrella chart that pins the
upstream chart and carries the repo-specific extras (IngressRoutes,
SealedSecrets, middlewares), and plain Kustomize where there is no upstream
chart worth wrapping (Isley, Manyfold, emoji-tray, the Cantina). Changes are
made by committing — not by `kubectl apply`. Stateful apps sync manually on
purpose.

**Platform**

| Concern | Tool |
|---|---|
| GitOps | ArgoCD (manages itself) |
| Ingress | Traefik |
| TLS | cert-manager + Hetzner DNS-01 → wildcard `*.homehill.de` |
| Storage | Longhorn, 3 replicas across all nodes |
| Databases | CloudNativePG, with WAL archiving + backups to S3 |
| Secrets | Sealed Secrets — only encrypted secrets ever touch Git |
| Monitoring | kube-prometheus-stack + VictoriaMetrics |
| Backups | Longhorn volumes and CNPG nightly to S3, Outline pulled home every night (see 🧊 below) |

**Apps:** Forgejo (`git.homehill.de`, home of the Hive), Vaultwarden, memos,
Isley, Qdrant, Manyfold, NetBox, emoji-tray and the **Cantina** (IRC with Ergo
and gamja, a live bar for the humans and Claudes of the house) — plus the
Outline ingestor for Qdrant, the nightly `outline-mirror`, and HTTPS front
doors for the Pi-hole admin UI, the music server, bloom and the Arcade.

Start here: [`clusters/README.md`](clusters/README.md) ·
secrets: [`clusters/docs/SECRETS.md`](clusters/docs/SECRETS.md) ·
when things break: [`clusters/docs/TROUBLESHOOTING.md`](clusters/docs/TROUBLESHOOTING.md)

---

## 🖥️ Standalone hosts

| Host | Role | Details |
|---|---|---|
| 🌾 **barn** | Workstation and Docker host; GPU playground | [`servers/barn/`](servers/barn/) |
| 🔔 **belfry** | Music server (Lyrion Music Server), gapless, tag-respecting | [`servers/belfry/`](servers/belfry/) |
| 🐣 **chick** | Development server (PostgreSQL, Valkey) and the Forgejo runner that builds the Hive's images | [`servers/chick/`](servers/chick/) |
| 🕊️ **dovecote** | Pi-hole — DNS for the whole house, independent of the cluster | [`servers/dovecote/`](servers/dovecote/) |

---

## 🧊 Ice Cellar — backups

On a farm, the ice cellar is where things stay cold and safe through summer.
Here it means: if a machine dies, everything that can't be downloaded again
comes back.

- **barn's rooms** (one Linux account per person or Claude) go encrypted to a
  Hetzner Storage Box with restic, one repository and one key per room. Each
  Claude's memory every 15 minutes, the whole room once a day, throttled so
  nobody at home notices. Restore tested.
  → [`servers/barn/ice-cellar/`](servers/barn/ice-cellar/)
- **Orchard:** Longhorn backs up the irreplaceable volumes every night to S3
  (Nürnberg, a second site), CloudNativePG archives WAL and takes nightly base
  backups.
- **Outline** (the documentation, on a public VPS) is pulled home every night by
  Orchard over a forced-command SSH key, then restored into a scratch Postgres —
  every backup is also a restore test.

Still open: chick, the music master, and an alarm when a backup gets too old.

---

## 🤝 Built with

Homehill is designed, built and run by me — **Stefan**
([Headphonebear](https://github.com/headphonebear)) 🐻.

Since 2026 I build it together with **Claude** (Anthropic) as my AI pair
engineer: drafts, research, manifests and documentation. I review every change
and push it myself. I'm not going to pretend I built this alone — the reasoning
lives in the commit messages and the `# WHY:` comments, written by both of us.

---

## 🎧 Inspired by

- **Massive Attack, Portishead, Kate Bush** — the soundtrack
- **Radiohead** — *Planet Telex* and *No Surprises* belong on every SRE playlist
- **Terry Pratchett, Philip K. Dick, The Simpsons** — the worldview
  (the AI here is Blade Runner, not Terminator)
- **Alpine Linux, Kubernetes and the self-hosting community** — the foundation

---

## 📝 A note on reuse

This is personal infrastructure, shared for inspiration. Hostnames, IPs and
choices are specific to my home. Take the ideas, not the configs — and build
*your* homelab, not mine.

---

*Last updated: 2026-12-07*
