# Initial Ubuntu 22.04 VPS Setup

## 🎬 Scenario
You just spun up a fresh Ubuntu 22.04 VPS on DigitalOcean, Hetzner, or Contabo. The provider emails you root credentials. You log in as root over SSH and stare at a blank terminal. The server is completely open — no firewall, root login enabled, password auth on SSH, no Docker, no deploy user. One script sets all of this up: locks down SSH, configures the firewall, creates a non-root deploy user, and installs everything needed to run your Docker stack. You run it once and never touch it manually again.

## 🎯 What You'll Build
A `setup.sh` shell script that provisions a production-ready Ubuntu 22.04 VPS: hardens SSH, sets up UFW firewall, creates a `deploy` user with sudo and Docker access, and installs Docker and Docker Compose — all idempotent and safe to run multiple times.

## 📋 Prerequisites
- A fresh Ubuntu 22.04 VPS (DigitalOcean Droplet, Hetzner Cloud, Contabo, AWS EC2, etc.)
- Root SSH access to the server (your provider sends this after provisioning)
- Your SSH public key on your local machine (`~/.ssh/id_ed25519.pub` or similar)

## 🔬 How It Works

**`set -euo pipefail`** — the safety net for shell scripts. `-e` exits immediately if any command fails. `-u` exits on undefined variables. `-o pipefail` makes pipes fail if any command in the pipe fails. Without this, a failed `apt-get install` would be silently ignored and the script would continue in a broken state.

**Creating the `deploy` user** — you never want to run your app as root. The `deploy` user has sudo access (for `docker compose` restarts) but is not root. GitHub Actions will SSH in as this user. Your app containers run as non-root inside Docker.

**SSH key-only login** — after this script runs, SSH password login is disabled. `PermitRootLogin no` means even knowing the root password doesn't help an attacker. The only way in is with an SSH private key. This eliminates the entire class of brute-force attacks.

**UFW (Uncomplicated Firewall)** — allows only three ports: 22 (SSH), 80 (HTTP), 443 (HTTPS). Everything else is blocked. Your Postgres and Redis ports are NOT opened — they're only accessible from within Docker's internal network.

**Docker socket group** — adding `deploy` to the `docker` group lets the deploy user run Docker commands without `sudo`. This is important for your CD workflow: `docker compose pull && docker compose up -d` should work without a password prompt.

## 💻 The Files

### `setup.sh`
Run this as root on a fresh server. It's designed to be idempotent — running it twice is safe.

## 🚀 How to Use It

```bash
# On your LOCAL machine first — get your public key ready
cat ~/.ssh/id_ed25519.pub
# Copy the output — you'll paste it into the script below

# Step 1: Copy the script to your server
scp vps_setup/007_initial_server_setup/setup.sh root@YOUR_SERVER_IP:/root/setup.sh
# YOUR_SERVER_IP: the IP address shown in your provider's dashboard after provisioning

# Step 2: SSH into your server as root
ssh root@YOUR_SERVER_IP

# Step 3: Edit the script to set your public key and username
nano /root/setup.sh
# Set DEPLOY_USER (e.g. "deploy")
# Set DEPLOY_SSH_KEY to your public key (the cat output from above)

# Step 4: Make it executable and run it
chmod +x /root/setup.sh
./setup.sh

# Step 5: From your LOCAL machine, test the new setup
ssh deploy@YOUR_SERVER_IP        # should work with your SSH key
ssh root@YOUR_SERVER_IP          # should now be refused (PermitRootLogin no)

# Step 6: Verify Docker works as deploy user
ssh deploy@YOUR_SERVER_IP "docker run --rm hello-world"
```

## ⚠️ Common Mistakes & Pitfalls

1. **Running the script without first setting your SSH key** — the script disables password auth. If you forgot to add your public key, you get locked out. Always verify SSH key auth works BEFORE disabling passwords. The script does this check — don't skip it.

2. **Not opening port 80/443 before installing Certbot** — Certbot's HTTP-01 challenge requires port 80 to be reachable. If UFW blocks it, cert issuance fails. The firewall rules in this script allow 80 and 443.

3. **Adding deploy user to `docker` group and forgetting to log out/in** — group changes don't take effect in the current session. After running the script, the `deploy` user must log out and back in (or `newgrp docker`) before Docker commands work without sudo.

4. **Choosing a weak `DEPLOY_USER` name** — names like `admin` or `ubuntu` are targeted by automated scanners. Use a non-obvious name. This doesn't eliminate brute force attempts, but key-only auth means it doesn't matter.

## 🔒 Security Considerations
- `PermitRootLogin no` — root should never SSH in. If you need root, `sudo -i` from the deploy user.
- `PasswordAuthentication no` — key-only auth eliminates brute force. Make sure you have your private key backed up before enabling this.
- The deploy user has `NOPASSWD: ALL` sudo — this is a tradeoff for automation. For higher security, scope sudo to specific commands only (e.g., just `docker compose`).
- Run `unattended-upgrades` to auto-install security patches: `apt-get install unattended-upgrades -y`

## 🔗 Related Concepts
- `nginx/008_reverse_proxy_fastapi` — set up Nginx after this script runs
- `ssl_https/009_certbot_letsencrypt` — add HTTPS after Nginx is configured
- `github_actions_cd/007_deploy_on_push` — your CD workflow SSHes in as the deploy user

## 📈 What to Add Next
Add `fail2ban` to automatically ban IPs that make repeated failed SSH attempts. Even with key-only auth, log noise from scanners can obscure real issues. `fail2ban` silences the noise.
