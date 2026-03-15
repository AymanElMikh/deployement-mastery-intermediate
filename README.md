# 🚀 DevOps & Deployment Mastery
### Real-world scenarios: Docker · GitHub Actions · VPS · Nginx · SSL · Monitoring

> Every concept here is a working file you can copy into a real project — not a tutorial, a toolkit.

---

## 📊 Progress

![Concepts Covered](https://img.shields.io/badge/concepts%20covered-10-brightgreen)
![Categories](https://img.shields.io/badge/categories%20started-7-blue)
![Status](https://img.shields.io/badge/status-session%201%20complete-green)

---

## 🗺️ The Big Picture — What You're Building Toward

Every concept in this repo is a piece of this pipeline:

```
 Your Code
    │
    ▼
┌─────────────────────────────────────────────────────────────────┐
│  GitHub Push to main                                            │
│       │                                                         │
│       ▼                                                         │
│  GitHub Actions CI ──► Run tests, lint, build Docker image      │
│       │                                                         │
│       ▼ (only if CI passes)                                     │
│  GitHub Actions CD ──► SSH into VPS, pull new image, restart    │
│                                                                 │
│  VPS (Ubuntu 22.04)                                             │
│  ├── Nginx (reverse proxy + SSL)                                │
│  ├── FastAPI app container                                      │
│  ├── PostgreSQL container (named volume → data survives)        │
│  └── Redis container                                            │
└─────────────────────────────────────────────────────────────────┘
    │
    ▼
 https://yourdomain.com  ✅ Live, HTTPS, auto-deployed
```

---

## 🗂️ Categories Overview

| # | Category Key | Focus | Covered |
|---|--------------|-------|---------|
| 1 | `docker_basics` | Dockerfiles, images, containers, layers, caching | 2 |
| 2 | `docker_compose` | Multi-container apps, volumes, networking, env files | 1 |
| 3 | `github_actions_ci` | Triggers, jobs, steps, caching, matrix builds | 2 |
| 4 | `github_actions_cd` | SSH deploy, deploy on tag, rollback workflows | 0 |
| 5 | `vps_setup` | Provisioning, SSH keys, firewall, deploy user | 1 |
| 6 | `nginx` | Reverse proxy, static files, multiple domains | 1 |
| 7 | `ssl_https` | Let's Encrypt, Certbot, auto-renewal, HTTPS redirect | 1 |
| 8 | `secrets_management` | GitHub Secrets, .env, runtime injection | 1 |
| 9 | `zero_downtime_deploy` | Blue-green, health checks, rolling restarts | 0 |
| 10 | `monitoring_logging` | Container logs, Prometheus, Grafana, alerting | 0 |
| 11 | `database_in_prod` | Postgres in Docker, volumes, backups, migrations | 0 |
| 12 | `environment_management` | Dev/staging/prod parity, .env.example patterns | 0 |
| 13 | `shell_scripting` | Deploy scripts, health checks, cron, backups | 0 |
| 14 | `domain_dns` | A records, subdomains, TTL, Cloudflare basics | 0 |
| 15 | `incident_response` | Reading logs, rolling back, restart policies | 0 |

---

## 📋 Coverage Tracker

| ID | Category | Concept Title | Folder | Key Files | Date |
|----|----------|---------------|--------|-----------|------|
| 001 | docker_basics | Dockerizing a FastAPI App | [docker_basics/001_fastapi_dockerfile](docker_basics/001_fastapi_dockerfile/) | `Dockerfile`, `.dockerignore` | 2026-03-15 |
| 002 | docker_basics | Multi-Stage Docker Build | [docker_basics/002_multistage_build](docker_basics/002_multistage_build/) | `Dockerfile` | 2026-03-15 |
| 003 | docker_compose | FastAPI + Postgres + Redis Stack | [docker_compose/003_fastapi_postgres_redis](docker_compose/003_fastapi_postgres_redis/) | `docker-compose.yml`, `.env.example` | 2026-03-15 |
| 005 | github_actions_ci | Auto-Run Tests on Push | [github_actions_ci/005_test_on_push](github_actions_ci/005_test_on_push/) | `.github/workflows/ci.yml` | 2026-03-15 |
| 006 | github_actions_ci | Build and Push Docker Image | [github_actions_ci/006_build_push_image](github_actions_ci/006_build_push_image/) | `.github/workflows/build.yml` | 2026-03-15 |
| 007 | vps_setup | Initial Ubuntu 22.04 VPS Setup | [vps_setup/007_initial_server_setup](vps_setup/007_initial_server_setup/) | `setup.sh` | 2026-03-15 |
| 008 | nginx | Nginx Reverse Proxy for FastAPI | [nginx/008_reverse_proxy_fastapi](nginx/008_reverse_proxy_fastapi/) | `nginx.conf` | 2026-03-15 |
| 009 | ssl_https | HTTPS with Let's Encrypt + Certbot | [ssl_https/009_certbot_letsencrypt](ssl_https/009_certbot_letsencrypt/) | `certbot-setup.sh` | 2026-03-15 |
| 010 | secrets_management | Managing Secrets with GitHub Actions | [secrets_management/010_github_secrets_env](secrets_management/010_github_secrets_env/) | `.env.example`, `deploy-with-secrets.yml` | 2026-03-15 |

---

## 📅 Session Log

| Session | Date | Categories | IDs Covered | Concepts Added |
|---------|------|------------|-------------|----------------|
| 1 | 2026-03-15 | docker_basics, docker_compose, github_actions_ci, vps_setup, nginx, ssl_https, secrets_management | 001–003, 005–010 | 10 |

---

## 🔗 How These 10 Concepts Connect

These first 10 concepts form the foundation of a complete deployment pipeline. Here's the order to study them if you're building from scratch:

```
001 (Dockerfile) ──► 002 (Multi-stage, smaller image)
        │
        ▼
003 (Compose: FastAPI + Postgres + Redis)
        │
        ▼
010 (Secrets: .env pattern + GitHub Secrets)
        │
        ▼
005 (CI: test on every push)
        │
        ▼
006 (CI: build & push Docker image to ghcr.io)
        │
        ▼
007 (VPS: provision server, SSH, firewall, Docker)
        │
        ▼
008 (Nginx: reverse proxy in front of your app)
        │
        ▼
009 (SSL: HTTPS with Certbot — site is live!)
```

---

## 🚀 Recommended Learning Path

For total beginners to DevOps:
```
docker_basics → docker_compose → vps_setup → nginx → ssl_https
→ github_actions_ci → github_actions_cd → secrets_management
→ database_in_prod → monitoring_logging
```

Or jump straight to:
```
New session — full pipeline
```
...to get one connected end-to-end scenario across all categories at once.

---

## 💡 How to Use This Repo

Each concept folder contains:
- `README.md` — scenario, explanation, how to use it, common mistakes
- Real deployment files (`Dockerfile`, `docker-compose.yml`, `.github/workflows/*.yml`, `nginx.conf`, `setup.sh`, etc.)

Files are designed to be copied directly into your project:
```bash
# Example: use a concept's Dockerfile in your own project
cp docker_basics/001_fastapi_dockerfile/Dockerfile ./
cp docker_basics/001_fastapi_dockerfile/.dockerignore ./

# Example: use a workflow
cp github_actions_ci/005_test_on_push/.github/workflows/ci.yml \
   your-project/.github/workflows/ci.yml
```

---

## 🔑 Reference Stack

All concepts are built around this consistent stack so they compose together:

| Layer | Technology |
|-------|------------|
| App | FastAPI (Python 3.12) |
| Database | PostgreSQL 16 |
| Cache | Redis 7 |
| Server | Ubuntu 22.04 VPS |
| Container Registry | GitHub Container Registry (ghcr.io) |
| CI/CD | GitHub Actions |
| Proxy | Nginx |
| SSL | Let's Encrypt + Certbot |
| Migrations | Alembic |
