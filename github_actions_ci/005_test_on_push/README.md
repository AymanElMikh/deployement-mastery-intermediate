# Auto-Run Tests on Every Push with GitHub Actions

## 🎬 Scenario
Your team keeps merging broken code to `main`. Someone pushes without running tests, the next deploy fails, and whoever's on-call gets paged at 11pm. You've said "run the tests before you push" at least five times this week. Here's how you make it structurally impossible to merge untested code: a GitHub Actions workflow that automatically runs your full test suite on every push and every pull request, and blocks the merge if anything fails.

## 🎯 What You'll Build
A `.github/workflows/ci.yml` workflow that triggers on every push and pull request, installs Python dependencies with caching, and runs pytest — with the result visible directly on the PR as a green checkmark or red X.

## 📋 Prerequisites
- A GitHub repository with a FastAPI project
- `pytest` and any test dependencies in `requirements-dev.txt` (or `requirements.txt`)
- At least one test file (e.g. `tests/test_main.py`)
- GitHub repository with Actions enabled (it is by default)

## 🔬 How It Works

**Triggers (`on:`)** — `push` fires when anyone pushes any branch. `pull_request` fires when a PR is opened or updated. Together they ensure every code path through your repo is tested before it can be merged.

**`actions/setup-python@v5` with `cache: "pip"`** — this caches your pip dependencies between runs. On the first run, pip downloads everything fresh (~60 seconds for a typical project). On subsequent runs where `requirements.txt` hasn't changed, the cache restores in ~5 seconds. This is the single most impactful CI speed optimization.

**`pip install -r requirements-dev.txt`** — you should have two requirements files: `requirements.txt` for prod dependencies and `requirements-dev.txt` for test-only deps (pytest, httpx for testing FastAPI, etc.). Only install what you need in each environment.

**`pytest --tb=short -v`** — `--tb=short` gives concise tracebacks (not walls of text), `-v` shows each test name passing or failing. In CI you want readable output at a glance.

**Pinned action versions (`@v4`, `@v5`)** — never use `@main` or `@latest`. Actions are third-party code that runs in your repo with full access to your secrets. A hijacked "latest" could exfiltrate your `GITHUB_TOKEN`. Pin to a specific version that your team has reviewed.

## 💻 The Files

### `.github/workflows/ci.yml`
The complete workflow — save this to `.github/workflows/ci.yml` in your repo root.

## 🚀 How to Use It

```bash
# 1. Create the workflows directory if it doesn't exist
mkdir -p .github/workflows

# 2. Copy the workflow file
cp github_actions_ci/005_test_on_push/.github/workflows/ci.yml \
   .github/workflows/ci.yml

# 3. Commit and push
git add .github/workflows/ci.yml
git commit -m "ci: add test workflow on push and PR"
git push

# 4. Watch it run
# Go to your repo on GitHub → Actions tab
# You'll see your workflow running within seconds

# 5. Protect your main branch (recommended)
# GitHub → Settings → Branches → Add rule
# Branch name pattern: main
# ✅ Require status checks to pass before merging
# ✅ Search for and select "test" (your job name)
# This makes the green CI check REQUIRED before any PR can merge
```

To test locally before pushing (using `act`):
```bash
# Install act: https://github.com/nektos/act
brew install act   # macOS
# Then run the workflow locally:
act push
```

## ⚠️ Common Mistakes & Pitfalls

1. **Not splitting requirements** — putting `pytest`, `httpx`, and coverage tools in `requirements.txt` means they get installed in your production Docker image. Use `requirements-dev.txt` for test dependencies and only install it in CI.

2. **Not protecting the branch** — the workflow runs and shows a red X, but the merge button is still green. Without branch protection rules, the CI is just a suggestion. Enable required status checks in GitHub branch settings to make it actually block bad merges.

3. **Tests that pass locally but fail in CI** — usually because your tests depend on environment variables or a running database that exists locally but not in CI. Either mock those dependencies or use a service container in your workflow (see the database testing pattern in the workflow comments).

4. **Using `@main` for actions** — if any action you depend on gets compromised, it runs in your pipeline with access to all your secrets. Always pin to a version tag.

## 🔒 Security Considerations
- The `GITHUB_TOKEN` secret is available automatically in every workflow. It has read/write access to your repo. Don't print it or expose it in logs.
- `pull_request` events from forks run with a read-only token and no access to secrets — this is correct and safe behavior for public repos.
- Be careful with `pull_request_target` — it runs with the base repo's secrets even for forks, and is a common source of secret exposure vulnerabilities.

## 🔗 Related Concepts
- `github_actions_ci/006_build_push_image` — build and push a Docker image after tests pass
- `github_actions_cd/007_deploy_on_push` — deploy to your VPS only when CI passes
- `secrets_management/010_github_secrets_env` — how to safely use secrets in workflows

## 📈 What to Add Next
Add a matrix build to test against multiple Python versions (`3.11`, `3.12`) simultaneously — this is one extra `strategy.matrix` block and catches version-specific bugs before they reach production.
