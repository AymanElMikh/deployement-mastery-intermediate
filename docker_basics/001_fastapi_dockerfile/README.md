# Dockerizing a FastAPI App

## 🎬 Scenario
You just finished building a FastAPI app that works perfectly on your laptop. Your teammate says "just push it to the server." But the server has Python 3.9, you're using 3.12 features, and the Postgres client library needs system packages your teammate's machine doesn't have. Without Docker, this becomes a 2-hour "works on my machine" debugging session. With this Dockerfile, your app runs identically everywhere — your laptop, your teammate's machine, and production.

## 🎯 What You'll Build
A production-ready `Dockerfile` and `.dockerignore` that packages your FastAPI app into a lean, secure, cached-layer image ready to run on any machine or deploy to any server.

## 📋 Prerequisites
- Docker installed locally (`docker --version` should work)
- A FastAPI project with a `requirements.txt`
- Your main FastAPI app in `main.py` (or adjust `CMD` accordingly)

## 🔬 How It Works

**Layer caching** is the most important optimization here. Docker caches each layer (each instruction) and only rebuilds from the first changed layer down. By copying `requirements.txt` first and installing dependencies before copying your source code, your deps are cached as long as `requirements.txt` doesn't change. This turns a 2-minute build into a 5-second one on most pushes.

**`python:3.12-slim`** — the `-slim` variant strips out dev tools, compilers, and manuals. It's ~50MB vs ~350MB for the full image. We get a much smaller attack surface and faster pulls. Only use the full image if you need to compile native extensions (and even then, prefer multi-stage builds — see `002_multistage_build`).

**Non-root user** — by default Docker runs as root inside containers. If an attacker exploits your app, they get a root shell inside your container. Creating a dedicated user and switching to it with `USER appuser` means they'd get a locked-down user instead. Cost: one line. Reward: massive security improvement.

**`--no-cache-dir`** — pip's cache is useless inside a Docker build because it lives in a layer that gets thrown away. Skipping it shaves megabytes off the final image size.

**`0.0.0.0` binding** — Uvicorn defaults to `127.0.0.1`, which is only accessible from inside the container. You must bind to `0.0.0.0` so the port is reachable from outside.

## 💻 The Files

### `Dockerfile`
```dockerfile
FROM python:3.12-slim          # pinned version, slim = smaller image
WORKDIR /app
COPY requirements.txt .        # copy only this first — enables layer caching
RUN pip install --no-cache-dir -r requirements.txt
COPY . .                       # source code copied after deps (cache-friendly)
RUN useradd -m appuser && chown -R appuser /app
USER appuser                   # never run as root in production
EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
```

### `.dockerignore`
Tells Docker what NOT to copy into the image. Without this, `.git/`, `__pycache__/`, and any `.env` files would be baked into your image — leaking secrets and bloating size.

## 🚀 How to Use It

```bash
# 1. Copy the Dockerfile and .dockerignore to your project root
cp docker_basics/001_fastapi_dockerfile/Dockerfile ./
cp docker_basics/001_fastapi_dockerfile/.dockerignore ./

# 2. Build the image (run from your project root)
docker build -t my-fastapi-app:latest .

# 3. Run it locally to test
docker run -p 8000:8000 my-fastapi-app:latest

# 4. Open http://localhost:8000/docs — you should see your FastAPI docs

# 5. Check the image size
docker images my-fastapi-app

# 6. See all running containers
docker ps

# 7. Stop the container
docker stop $(docker ps -q --filter ancestor=my-fastapi-app:latest)
```

If your app needs environment variables (DB connection, API keys), pass them at runtime:
```bash
docker run -p 8000:8000 \
  -e DATABASE_URL=postgresql://user:pass@host:5432/db \
  -e SECRET_KEY=your-secret-key \
  my-fastapi-app:latest
```
Never hardcode these in the Dockerfile. See `secrets_management/010_github_secrets_env` for the full pattern.

## ⚠️ Common Mistakes & Pitfalls

1. **`COPY . .` before installing deps** — you'll reinstall all packages on every single code change, turning 5-second builds into 2-minute builds. Always copy `requirements.txt` first.

2. **Forgetting `0.0.0.0`** — your app starts, `docker run` exits cleanly, but nothing is reachable. The app is listening on `127.0.0.1` inside the container, which is not the container's network interface. Always use `--host 0.0.0.0`.

3. **Using `FROM python:latest`** — "latest" resolves to a different version every time you build. Your CI builds Python 3.12 today; 6 months later it builds 3.13. Something breaks. Always pin: `python:3.12-slim`.

4. **Not using `.dockerignore`** — your `.env` file with real database credentials gets baked into the image. If you ever push that image to a public registry, your credentials are public. `.dockerignore` your `.env` files always.

## 🔒 Security Considerations
- `.env` and `.env.*` must be in `.dockerignore` — verify this before every first push to a new registry
- The `appuser` has no sudo rights by design — if your app needs to write files, `chown` the directories to `appuser` during the build (as shown above with `/app`)
- Never run `pip install` as root in production and then switch users — the installed packages will be root-owned. Install then switch, or install as the user from the start.
- Regularly update your base image tag to pull security patches: `python:3.12-slim` gets patched upstream; rebuild your image regularly

## 🔗 Related Concepts
- `docker_basics/002_multistage_build` — reduce image size further with build/runtime stages
- `docker_compose/003_fastapi_postgres_redis` — connect this container to Postgres + Redis
- `secrets_management/010_github_secrets_env` — inject secrets at runtime, never at build time

## 📈 What to Add Next
Add a multi-stage build to compile any native dependencies in a `builder` stage and copy only the artifacts to the final `runtime` stage — this can cut your image size by 60%+ when you have heavy deps like `pandas` or `numpy`.
