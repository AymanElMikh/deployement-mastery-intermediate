# Multi-Container FastAPI + Postgres + Redis Stack

## 🎬 Scenario
You're building a FastAPI app that needs a real database and a cache layer. Running three separate `docker run` commands, manually wiring them together with network flags, and remembering which ports map where is a nightmare. Every time you restart your laptop you spend 15 minutes getting everything running again. Docker Compose turns your entire stack into one command: `docker compose up`. One file describes all three services, their connections, their volumes, and their environment — and your whole team runs the exact same stack with zero setup friction.

## 🎯 What You'll Build
A `docker-compose.yml` that orchestrates FastAPI, PostgreSQL 16, and Redis 7 as three connected services with named volumes for data persistence, proper health checks, and environment variable management via a `.env` file.

## 📋 Prerequisites
- Docker and Docker Compose v2 installed (`docker compose version` should return v2.x)
- The Dockerfile from `docker_basics/001_fastapi_dockerfile` in your project root
- A `.env` file based on `.env.example` (copy and fill in values)

## 🔬 How It Works

**Named volumes (`postgres_data`, `redis_data`)** — Docker volumes persist data outside the container filesystem. Without a named volume, all your Postgres data is deleted every time you run `docker compose down`. With a named volume, the data lives on in Docker's volume store and is reattached on the next `docker compose up`.

**`depends_on` with `condition: service_healthy`** — without this, your FastAPI app starts immediately and tries to connect to Postgres before it's ready, crashing with a connection error on every cold start. The `healthcheck` on Postgres runs `pg_isready` every 5 seconds; your app only starts after Postgres passes 3 consecutive health checks.

**`networks: app_network`** — all services are on an explicit internal network. Services communicate using their service name as hostname: `fastapi` connects to Postgres at `postgres:5432`, not `localhost:5432`. The Postgres port is NOT published to the host by default — it's only reachable by other services on `app_network`.

**`env_file: .env`** — secrets live in a `.env` file that is NOT committed to git (see `.gitignore`). The `.env.example` file IS committed — it shows teammates what variables they need to set without exposing real values.

**`restart: unless-stopped`** — if a container crashes, Docker restarts it automatically. "Unless-stopped" means it restarts on crash or server reboot but won't restart if you manually ran `docker compose stop`.

## 💻 The Files

### `docker-compose.yml`
Three services: `fastapi`, `postgres`, `redis` with networking, volumes, health checks, and env injection.

### `.env.example`
Template showing all required environment variables. Copy to `.env` and fill in real values.

## 🚀 How to Use It

```bash
# 1. Copy files to your project
cp docker_compose/003_fastapi_postgres_redis/docker-compose.yml ./
cp docker_compose/003_fastapi_postgres_redis/.env.example ./.env.example

# 2. Create your actual .env file (NEVER commit .env to git)
cp .env.example .env

# 3. Edit .env and fill in real values
# DATABASE_URL=postgresql://appuser:strongpassword@postgres:5432/appdb
# REDIS_URL=redis://redis:6379
# SECRET_KEY=$(openssl rand -hex 32)   <- run this to generate a secret key

# 4. Make sure your Dockerfile is in the project root
# (from docker_basics/001_fastapi_dockerfile)

# 5. Start all services
docker compose up --build

# 6. Test the app
curl http://localhost:8000/health

# 7. Connect to Postgres to verify (useful for debugging)
docker compose exec postgres psql -U appuser -d appdb

# 8. Run in detached mode (background) for dev
docker compose up -d --build

# 9. View logs for a specific service
docker compose logs -f fastapi

# 10. Stop everything (data persists in volumes)
docker compose down

# 11. Stop AND delete volumes (DESTROYS DATA — use carefully)
docker compose down -v
```

## ⚠️ Common Mistakes & Pitfalls

1. **Using `localhost` as the DB host in your app** — inside Docker Compose, services talk to each other by service name. Your `DATABASE_URL` must use `postgres` (the service name), not `localhost`. `localhost` inside the `fastapi` container refers to the FastAPI container itself, not the Postgres container.

2. **`depends_on` without health checks** — `depends_on: postgres` alone only waits for the container to start, not for Postgres to be ready to accept connections. The first 2-3 seconds after Postgres starts, it's initializing — your app will crash. Always add `condition: service_healthy`.

3. **Not adding `.env` to `.gitignore`** — your database password, secret key, and API keys end up in your git history. They're exposed forever even after you delete the file, because git history is permanent. Add `.env` to `.gitignore` before your first commit.

4. **`docker compose down -v` in production** — this destroys your named volumes and all database data. Only use `-v` when you intentionally want a clean slate.

## 🔒 Security Considerations
- Postgres is on an internal network and not exposed to the host — good. Only expose it (`ports: "5432:5432"`) temporarily for debugging, never in production.
- Use strong, randomly generated passwords. `openssl rand -hex 32` for secrets, `openssl rand -base64 24` for passwords.
- Redis has no password in the example — add `requirepass` to your Redis config for any environment beyond local dev.

## 🔗 Related Concepts
- `docker_basics/001_fastapi_dockerfile` — the Dockerfile this compose file builds
- `docker_compose/004_compose_healthchecks` — deeper dive into health check patterns
- `secrets_management/010_github_secrets_env` — how to inject these secrets in CI/CD

## 📈 What to Add Next
Add an `adminer` service (a web-based DB admin UI) behind a `profiles: ["debug"]` flag so it only starts when you explicitly run `docker compose --profile debug up` — useful for local dev without shipping a DB admin panel to prod.
