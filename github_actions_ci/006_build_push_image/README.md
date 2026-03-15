# Build and Push Docker Image to GitHub Container Registry

## 🎬 Scenario
Your CI tests pass. Now what? Your VPS needs to pull the latest image to deploy. You could SSH in, git pull, and rebuild manually — but that means downtime, manual work, and it won't scale past one server. Instead, you build the Docker image in CI, push it to GitHub Container Registry (ghcr.io) — which is free and directly integrated with your GitHub repo — and tag it with the exact commit SHA so you can roll back to any previous version in 30 seconds.

## 🎯 What You'll Build
A `.github/workflows/build.yml` workflow that builds your Docker image on every push to `main`, pushes it to `ghcr.io/{owner}/{repo}:latest` and `ghcr.io/{owner}/{repo}:{sha}`, and only runs after CI tests pass.

## 📋 Prerequisites
- A GitHub repository with a Dockerfile in the root
- CI test workflow from `github_actions_ci/005_test_on_push` set up
- GitHub Container Registry enabled (it is by default for all GitHub accounts)
- No external registry account needed — ghcr.io is free and built-in

## 🔬 How It Works

**`needs: test`** — this workflow has two jobs: `test` (the same pytest run from concept 005) and `build-and-push`. The `needs:` keyword creates a dependency chain. If tests fail, the build job is skipped entirely. Your registry only ever holds images that passed tests.

**`permissions: packages: write`** — by default GitHub Actions workflows have read-only access to packages (the registry). You must explicitly grant write access to push images. This is intentional — principle of least privilege.

**`GITHUB_TOKEN`** — you don't need to create a Personal Access Token or set up any secrets to push to ghcr.io. The `GITHUB_TOKEN` secret is automatically available in every workflow and has permission to push to your repo's registry (with `packages: write`).

**`docker/metadata-action`** — automatically generates image tags from git context. It produces:
- `ghcr.io/owner/repo:latest` — always points to newest main build
- `ghcr.io/owner/repo:sha-a1b2c3d` — immutable tag pointing to this exact commit
- Date-based tags for time-based rollback

**`docker/build-push-action` with `cache-from` / `cache-to`** — uses GitHub Actions cache to store Docker layer cache between builds. If only your source code changed (not requirements), the dependency layers are loaded from cache and the build completes in seconds instead of minutes.

**`--platform linux/amd64`** — if you're developing on an M1/M2 Mac (ARM), your local image won't run on a typical x86 VPS. Building with `--platform linux/amd64` in CI ensures the image matches your server's architecture.

## 💻 The Files

### `.github/workflows/build.yml`
The complete build and push workflow.

## 🚀 How to Use It

```bash
# 1. Copy the workflow file
mkdir -p .github/workflows
cp github_actions_ci/006_build_push_image/.github/workflows/build.yml \
   .github/workflows/build.yml

# 2. Commit and push to trigger the workflow
git add .github/workflows/build.yml
git commit -m "ci: add docker build and push workflow"
git push origin main

# 3. Watch the build
# GitHub → Actions tab → "CI/CD — Build and Push Image"
# After it completes, you'll see your image at:
# GitHub → Packages tab → your image name

# 4. Pull and run your published image (replace OWNER and REPO)
docker pull ghcr.io/OWNER/REPO:latest
docker run -p 8000:8000 ghcr.io/OWNER/REPO:latest

# 5. Roll back to a previous commit
# Find the commit SHA in GitHub → Actions → your run → "Build and push" step
docker pull ghcr.io/OWNER/REPO:sha-a1b2c3d
docker tag ghcr.io/OWNER/REPO:sha-a1b2c3d ghcr.io/OWNER/REPO:latest
# Then restart your service with the new "latest"
```

To make your image public (so your VPS can pull without authentication):
```
GitHub → Settings → Packages → your image → Package settings → Change visibility → Public
```

If you keep it private, your VPS deploy workflow needs to `docker login ghcr.io` first using a token (see `github_actions_cd` concepts).

## ⚠️ Common Mistakes & Pitfalls

1. **Forgetting `permissions: packages: write`** — the workflow runs, the push step fails with "denied: installation not allowed to Write organization package". Add the `permissions` block to the job or workflow level.

2. **Building for wrong architecture** — you build on a GitHub-hosted runner (x86), your server is also x86 — you're fine. But if you ever switch to ARM-based servers (AWS Graviton, Ampere), you'll need multi-platform builds. The `platforms:` line in the workflow shows how.

3. **Using `:latest` as your only tag** — latest is mutable. Once you push a new build, you can't pull the old one by tag. Always also tag with the commit SHA so you can roll back precisely.

4. **Not caching Docker layers** — without `cache-from`/`cache-to`, every build reinstalls all Python packages from scratch. A project with 50 dependencies adds 90+ seconds to every build. The layer cache cuts this to near-zero when deps haven't changed.

## 🔒 Security Considerations
- `GITHUB_TOKEN` scope is scoped to this repository — it cannot push to other repos' registries
- The token expires at the end of the workflow run — not a persistent credential
- If your image is private, your VPS needs registry credentials to pull. Use `docker login ghcr.io -u USERNAME -p TOKEN` with a Personal Access Token that has `read:packages` scope only (not write)

## 🔗 Related Concepts
- `github_actions_ci/005_test_on_push` — the test job this workflow depends on
- `github_actions_cd/007_deploy_on_push` — use this built image to deploy to your VPS
- `docker_basics/001_fastapi_dockerfile` — the Dockerfile being built here

## 📈 What to Add Next
Add a `vulnerability-scan` job after the build using `aquasecurity/trivy-action` to scan your image for known CVEs before it's ever pulled to production. A 5-minute scan that could catch a critical vulnerability is worth the build time.
