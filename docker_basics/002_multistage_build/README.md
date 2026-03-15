# Multi-Stage Docker Build for FastAPI

## 🎬 Scenario
Your FastAPI app uses `psycopg2` (the Postgres driver), which needs `gcc`, `libpq-dev`, and other C build tools to compile. Your Docker image is ballooning to 800MB because of those compilers. Your deploys take 4 minutes just to pull the image. A senior dev on your team says "use a multi-stage build" — here's exactly what that means and how to do it, cutting your image from 800MB to under 200MB.

## 🎯 What You'll Build
A multi-stage `Dockerfile` with a `builder` stage that compiles native dependencies and a `runtime` stage that contains only the final artifacts — no compilers, no build tools, no bloat.

## 📋 Prerequisites
- Docker installed locally
- A FastAPI project with `psycopg2` or other compiled Python packages in `requirements.txt`
- Understanding of `001_fastapi_dockerfile` (the single-stage baseline)

## 🔬 How It Works

Docker builds images in layers. Each `FROM` instruction starts a **new stage**. You can `COPY --from=<stage>` to pull specific files from a previous stage into the current one.

**The strategy:**
1. **`builder` stage** — use the full Python image with all dev tools. Install everything, compile native extensions. This stage can be 800MB — it doesn't matter because it never ships.
2. **`runtime` stage** — start fresh from `python:3.12-slim`. Copy only the compiled packages from the `builder`. No compilers needed. Final image is lean.

**`COPY --from=builder /usr/local/lib/python3.12/site-packages /usr/local/lib/python3.12/site-packages`** — this is the key line. It copies the fully-compiled, fully-installed Python packages from the builder stage directly into the runtime stage. The linker, gcc, headers — none of that comes along.

**Why not just use `python:3.12-slim` and install system packages?** You'd have to leave `gcc` and `libpq-dev` in your final image to keep the compiled `.so` files working. Multi-stage lets you delete the workshop after building the furniture.

## 💻 The Files

### `Dockerfile`
Two `FROM` blocks — the builder stage does all the heavy lifting, the runtime stage ships.

## 🚀 How to Use It

```bash
# Build the multi-stage image
docker build -t my-fastapi-app:slim .

# Compare sizes — the difference will be dramatic
docker images my-fastapi-app

# Run and test
docker run -p 8000:8000 my-fastapi-app:slim

# If you want to inspect the builder stage (for debugging)
docker build --target builder -t my-fastapi-app:builder .
docker images my-fastapi-app
# builder tag shows the pre-slim size
```

To verify your compiled packages survived the copy:
```bash
docker run --rm my-fastapi-app:slim python -c "import psycopg2; print('psycopg2 OK')"
```

## ⚠️ Common Mistakes & Pitfalls

1. **Copying the wrong site-packages path** — if you're not on Python 3.12, the path `python3.12` in site-packages will be wrong. Match it to your `FROM python:X.Y-slim` version. Run `python -c "import site; print(site.getsitepackages())"` inside the builder stage to confirm.

2. **Missing shared libraries** — some packages compile against system `.so` files (e.g. `libpq.so.5` for psycopg2). These live in `/usr/lib` and `/usr/local/lib`, not in site-packages. You need to copy them too OR install the runtime-only system package (`libpq5`, not `libpq-dev`). The Dockerfile below handles this.

3. **Forgetting the non-root user in the runtime stage** — the user from the builder doesn't transfer. You must recreate it in the runtime stage.

4. **Not pinning the Python version across stages** — if `builder` uses `python:3.12` and runtime uses `python:3.12-slim`, they must be the same minor version. Mismatches can cause `.pyc` bytecode incompatibilities.

## 🔒 Security Considerations
- The runtime image has no compilers or build tools, which significantly shrinks the attack surface
- Even if an attacker gets RCE in your app, they can't easily compile new exploits inside the container
- Regularly rebuild to pull upstream security patches into your base images

## 🔗 Related Concepts
- `docker_basics/001_fastapi_dockerfile` — single-stage baseline to compare against
- `docker_compose/003_fastapi_postgres_redis` — run this image alongside Postgres and Redis
- `github_actions_ci/006_build_push_image` — build and push this image in CI

## 📈 What to Add Next
Add a `test` stage between `builder` and `runtime` that runs your pytest suite. If tests fail, the build fails and the runtime image is never produced — catching bugs before they ever reach a deployable artifact.
