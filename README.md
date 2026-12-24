# Apples Inventory — Containerized Web App (NodeJS + MongoDB + NGINX)

[![CI/CD - Security, Lint, Live E2E & GHCR Publish](https://github.com/shaititelbaum/octopus-apples-app/actions/workflows/ci.yml/badge.svg)](https://github.com/shaititelbaum/octopus-apples-app/actions/workflows/ci.yml)

A containerized, IaC-provisioned `"Hello World! 🍎"` web application that queries a seeded MongoDB database and renders the live apple count (`5`), fronted by an NGINX round-robin load balancer across two Red Hat UBI 9 NodeJS replicas with isolated frontend/backend Docker networks and automated GitHub Actions E2E testing.

---

## Architecture & Network Topology

```mermaid
flowchart LR
    User["Client / Browser\n(http://localhost:8080)"] -->|HTTP :8080 -> :80| LB

    subgraph frontend_net["frontend-net (Docker Bridge)"]
        LB["NGINX Load Balancer\nnginx:1.27-alpine\n(Round-Robin + Failover)"]
        App1["apples-web-1\nRed Hat UBI 9 NodeJS 20\nNon-Root UID 1001 (:3000)"]
        App2["apples-web-2\nRed Hat UBI 9 NodeJS 20\nNon-Root UID 1001 (:3000)"]
        LB --> App1
        LB --> App2
    end

    subgraph backend_net["backend-net (Private Docker Bridge — No Host Ports)"]
        App1 -->|TCP :27017| DB["apples-mongodb\nmongo:7.0\nAuto-seeded via init-fruits.js"]
        App2 -->|TCP :27017| DB
        Vol[("mongo-data\n(/data/db)")] -.-> DB
    end
```

---

## CI/CD Pipeline

```mermaid
flowchart LR
    Trigger["PR / Push to main"] --> Job1["Job 1: lint-and-security\nGitleaks · Compose Config · ShellCheck"]
    Job1 --> Job2["Job 2: e2e-provision-and-test\nBuild UBI 9 · Boot 4 Containers · Run 6 E2E Tests · Teardown"]
    Job2 -->|Merge to main only| Job3["Job 3: publish-image (CD)\nPush Immutable SHA + latest Image to GHCR"]
```

---

## Quick Start (From Scratch)

**Prerequisites:** Docker & Docker Compose v2 (`docker compose`).

```bash
# 1. Clone the repository
git clone https://github.com/shaititelbaum/octopus-apples-app.git
cd octopus-apples-app

# 2. Provision the entire stack cleanly from scratch
./scripts/provision.sh

# 3. Run automated end-to-end verification tests
./scripts/test.sh
```

Open **`http://localhost:8080`** in your browser — refresh a couple of times and watch the `Served by container` ID alternate between `app-1` and `app-2`.

**Teardown:**
```bash
docker compose down -v --remove-orphans
```

---

## Project Structure

```text
octopus-apples-app/
├── .github/workflows/ci.yml   # GitHub Actions CI: Gitleaks, ShellCheck, Compose check, live E2E test
├── app/
│   ├── Dockerfile             # Pinned Red Hat UBI 9 minimal NodeJS 20, layer-cached, non-root USER 1001
│   ├── .dockerignore          # Keeps host node_modules/metadata out of build context
│   ├── package.json           # Minimal deps: express + official mongodb v6 driver
│   └── server.js              # GET / (live apples HTML), GET /health (Mongo ping), SIGTERM shutdown
├── db/
│   └── init-fruits.js         # Auto-seeds fruitsdb.fruits with the 4 required fruit documents on first boot
├── nginx/
│   └── nginx.conf             # Round-robin upstream across app-1 & app-2 with automatic failover
├── scripts/
│   ├── provision.sh           # Clean from-scratch build, startup, and health wait
│   └── test.sh                # Verifies /health, HTML apples=5, 4 DB docs, LB round-robin, & DB isolation
└── docker-compose.yml         # 4-container, 2-network stack using DRY YAML anchors and pinned tags
```

---

## Key Design Decisions

- **Red Hat UBI 9 Minimal (`registry.access.redhat.com/ubi9/nodejs-20-minimal:9.5`):** Enterprise RHEL 9 base with minimal attack surface, pinned image version (no `:latest`), and non-root `USER 1001` (`1001:0` OpenShift-compatible permissions).
- **2-Network Isolation (`frontend-net` vs. `backend-net`):** Only `nginx` publishes a host port (`8080:80`). `mongodb` has no published host port and sits exclusively on `backend-net` — unreachable from the host and unreachable even from `nginx`.
- **Startup Ordering & Real Healthchecks:** `mongodb` runs a `mongosh` ping healthcheck; both NodeJS replicas wait for `mongodb` (`service_healthy`) and expose `/health` probed via Node's built-in `fetch` (no need to install `curl` into the minimal image); `nginx` waits for both app replicas to be healthy.
- **Observability-Ready (`/metrics`):** Exposes a native Prometheus exposition endpoint (`GET /metrics`) reporting live `apples_inventory_count`, per-replica `http_requests_total`, and `process_uptime_seconds` — ready to be scraped by Prometheus or OpenShift monitoring without bloating local startup with extra containers.
- **Full CI/CD Pipeline (GitHub Actions + GHCR):** On every PR and push, GitHub Actions runs Gitleaks, ShellCheck, `docker compose config`, and full from-scratch provisioning + all 6 live E2E tests on Ubuntu. On merges to `main`, it automatically builds and publishes an immutable commit-SHA-tagged Red Hat UBI 9 image (`ghcr.io/shaititelbaum/octopus-apples-app:sha-<commit>`) using least-privilege `GITHUB_TOKEN` (`packages: write`).

---

## AI Usage Disclosure

Per the exercise instructions: I used AI assistance to help scaffold the NodeJS/Express boilerplate and speed up documentation formatting. I directed the container architecture, Red Hat UBI 9 non-root setup, network isolation, NGINX load balancing, Git branch/PR workflow, and verified every component and test live from scratch.
