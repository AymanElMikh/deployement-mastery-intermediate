# Managing Secrets with GitHub Actions and .env Files

## 🎬 Scenario
Your teammate accidentally committed the `.env` file to the repo. Your database password, API keys, and JWT secret are now in the git history — visible to anyone who ever has or will have access to that repo. Even after deleting the file, the secret is in the history forever. This concept shows the correct pattern from the start: secrets live in GitHub Secrets (for CI/CD) and in a `.env` file that is gitignored (for local dev), injected at runtime — never baked into code or images.

## 🎯 What You'll Build
A `.env.example` file (safe to commit), a `.gitignore` that blocks secrets from ever being committed, and a GitHub Actions workflow that injects secrets at deploy time without exposing them in logs.

## 📋 Prerequisites
- A GitHub repository with Actions enabled
- Understanding of how `.env` files work in Docker Compose (see `docker_compose/003_fastapi_postgres_redis`)
- At least one secret to manage (database password, API key, JWT secret, etc.)

## 🔬 How It Works

**`.env.example` vs `.env`** — `.env.example` is a template that lives in git. It shows your team what variables exist without revealing real values. `.env` contains real secrets and is in `.gitignore`. The workflow for a new team member: `cp .env.example .env`, then fill in real values. They don't need to guess what variables exist.

**GitHub Secrets** — encrypted key-value pairs stored in GitHub, accessible in workflows as `${{ secrets.SECRET_NAME }}`. They are:
- Never visible in workflow logs (masked as `***`)
- Not accessible to forks (PRs from forks run without secrets)
- Encrypted at rest with libsodium
- Only decryptable during workflow execution

**Writing the `.env` file in the workflow** — during deployment, your workflow SSHes into the VPS and creates the `.env` file from GitHub Secrets. The file only exists on the server at runtime. The server's `.env` is created fresh on each deploy — always in sync with your GitHub Secrets.

**`echo "VAR=${{ secrets.VAR }}" >> .env`** — this is the injection pattern. Each secret becomes a line in the `.env` file. The `>>` appends; the file is created fresh first with `>`.

**Masking in logs** — GitHub automatically masks any string that matches a defined secret. If your secret accidentally appears in a log line, it shows as `***`. This is a safety net, not the primary control — never intentionally print secrets.

## 💻 The Files

### `.env.example`
The template that lives in git — shows structure, not values.

### `.gitignore`
The wall that keeps secrets out of git — must be set up on the very first commit.

### `.github/workflows/deploy-with-secrets.yml`
Shows how to inject secrets into a VPS deploy without logging them.

## 🚀 How to Use It

**Adding secrets to GitHub:**
```bash
# Go to: GitHub repo → Settings → Secrets and variables → Actions → New repository secret
# Add each secret:
#   Name: DATABASE_PASSWORD    Value: your-actual-db-password
#   Name: SECRET_KEY           Value: (run: openssl rand -hex 32)
#   Name: POSTGRES_PASSWORD    Value: your-postgres-password
#   Name: DEPLOY_SSH_KEY       Value: (your private key: cat ~/.ssh/id_ed25519)
```

**Local development setup:**
```bash
# 1. Copy the example file
cp .env.example .env

# 2. Fill in real values for local dev
nano .env

# 3. Verify .env is gitignored
git check-ignore .env
# Should output: .env

# 4. Never do this:
git add .env  # git will refuse if .gitignore is correct
```

**Generating secure secrets:**
```bash
# JWT / App secret key (64 hex chars = 256-bit key)
openssl rand -hex 32

# Database password (URL-safe, 32 chars)
openssl rand -base64 24 | tr '+/' '-_' | head -c 32

# API key (UUID format)
python3 -c "import uuid; print(uuid.uuid4())"
```

**Rotating a compromised secret:**
```bash
# 1. Generate new value
openssl rand -hex 32

# 2. Update in GitHub: Settings → Secrets → click the secret → Update
# 3. Update on server: SSH in, edit /opt/app/.env, restart services
# 4. The old value is invalidated immediately after step 2
# 5. Consider rotating dependent systems (revoking old DB password, etc.)
```

## ⚠️ Common Mistakes & Pitfalls

1. **Committing `.env` on the first commit before `.gitignore` is set up** — set up `.gitignore` as the very first thing, before any other files. Once a file is tracked by git, adding it to `.gitignore` doesn't remove it from history. Use `git filter-repo` to truly purge secrets from history (not `git rm`).

2. **Echoing secrets in workflows** — `echo "My password is ${{ secrets.PASSWORD }}"` — GitHub masks this as `***` in the UI, but the secret is still technically in the runner's process environment. Never print secrets, even for debugging.

3. **Using the same secrets for dev and production** — a leaked dev `.env` should not compromise production. Use different passwords, different API keys, different JWT secrets for each environment. This is also just good practice for debugging (different secrets = different logs = easier to trace issues).

4. **Storing secrets in workflow YAML** — `env: PASSWORD: "hardcoded"` in your workflow file. The file is in git. Anyone who can read your repo can read your password. Always use `${{ secrets.NAME }}`.

## 🔒 Security Considerations
- Rotate secrets periodically — at minimum when a team member leaves
- Use least-privilege credentials — your app's DB user should only have SELECT/INSERT/UPDATE on specific tables, not full superuser access
- Audit secret access: GitHub logs when secrets are accessed in workflows (Settings → Security → Audit log)
- Never put secrets in Docker image layers (ENV instructions in Dockerfile) — they're visible in `docker history`

## 🔗 Related Concepts
- `docker_compose/003_fastapi_postgres_redis` — the `.env.example` pattern for Compose
- `github_actions_ci/005_test_on_push` — how test workflows use secrets safely
- `github_actions_cd/007_deploy_on_push` — full deploy workflow that uses these patterns

## 📈 What to Add Next
Add a `detect-secrets` pre-commit hook that scans every commit for accidentally included secrets (API key patterns, connection strings, etc.) — it catches mistakes before they ever reach git history.
