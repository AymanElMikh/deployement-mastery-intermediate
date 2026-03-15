#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# VPS Initial Setup Script — Ubuntu 22.04
# Run as root on a fresh server.
# Idempotent: safe to run multiple times.
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

# ─── CONFIGURATION ────────────────────────────────────────────────────────────
# Edit these before running:

DEPLOY_USER="deploy"

# Your SSH public key (from: cat ~/.ssh/id_ed25519.pub on your local machine)
# REPLACE THIS — it will not work with the example value
DEPLOY_SSH_KEY="ssh-ed25519 AAAA...your-public-key-here... your@email.com"

# ─────────────────────────────────────────────────────────────────────────────

echo "==================================================================="
echo " VPS Setup — Ubuntu 22.04"
echo " Deploy user: ${DEPLOY_USER}"
echo "==================================================================="

# ─── 1. System updates ───────────────────────────────────────────────────────
echo ""
echo "[1/7] Updating system packages..."
apt-get update -qq
apt-get upgrade -y -qq
apt-get install -y -qq \
  curl \
  git \
  ufw \
  htop \
  nano \
  ca-certificates \
  gnupg \
  lsb-release \
  unattended-upgrades

echo "  ✓ System packages updated"

# ─── 2. Create deploy user ───────────────────────────────────────────────────
echo ""
echo "[2/7] Creating deploy user: ${DEPLOY_USER}..."

if id "${DEPLOY_USER}" &>/dev/null; then
  echo "  → User ${DEPLOY_USER} already exists, skipping creation"
else
  useradd -m -s /bin/bash "${DEPLOY_USER}"
  echo "  ✓ User created"
fi

# Add deploy user to sudo group
usermod -aG sudo "${DEPLOY_USER}"

# Allow deploy user to run sudo without password (needed for CD automation)
# Scope this to specific commands in high-security environments
if ! grep -q "${DEPLOY_USER}" /etc/sudoers.d/* 2>/dev/null; then
  echo "${DEPLOY_USER} ALL=(ALL) NOPASSWD:ALL" > "/etc/sudoers.d/${DEPLOY_USER}"
  chmod 440 "/etc/sudoers.d/${DEPLOY_USER}"
  echo "  ✓ Sudo configured (no password required)"
fi

# Set up SSH key for deploy user
SSH_DIR="/home/${DEPLOY_USER}/.ssh"
AUTH_KEYS="${SSH_DIR}/authorized_keys"

mkdir -p "${SSH_DIR}"
chmod 700 "${SSH_DIR}"

# Add key only if not already present
if ! grep -qF "${DEPLOY_SSH_KEY}" "${AUTH_KEYS}" 2>/dev/null; then
  echo "${DEPLOY_SSH_KEY}" >> "${AUTH_KEYS}"
  echo "  ✓ SSH key added"
else
  echo "  → SSH key already present, skipping"
fi

chmod 600 "${AUTH_KEYS}"
chown -R "${DEPLOY_USER}:${DEPLOY_USER}" "${SSH_DIR}"

echo "  ✓ Deploy user configured"

# ─── 3. Harden SSH ───────────────────────────────────────────────────────────
echo ""
echo "[3/7] Hardening SSH configuration..."

SSH_CONFIG="/etc/ssh/sshd_config"

# Backup original config
cp "${SSH_CONFIG}" "${SSH_CONFIG}.bak.$(date +%Y%m%d)" 2>/dev/null || true

# Apply security settings
# We use sed to update existing lines or append if not found
apply_sshd_setting() {
  local key="$1"
  local value="$2"
  if grep -q "^${key}" "${SSH_CONFIG}"; then
    sed -i "s/^${key}.*/${key} ${value}/" "${SSH_CONFIG}"
  elif grep -q "^#${key}" "${SSH_CONFIG}"; then
    sed -i "s/^#${key}.*/${key} ${value}/" "${SSH_CONFIG}"
  else
    echo "${key} ${value}" >> "${SSH_CONFIG}"
  fi
}

apply_sshd_setting "PermitRootLogin" "no"           # root cannot SSH in
apply_sshd_setting "PasswordAuthentication" "no"    # key-only auth
apply_sshd_setting "PubkeyAuthentication" "yes"
apply_sshd_setting "AuthorizedKeysFile" ".ssh/authorized_keys"
apply_sshd_setting "X11Forwarding" "no"
apply_sshd_setting "MaxAuthTries" "3"
apply_sshd_setting "LoginGraceTime" "20"

# Restart SSH (new settings take effect — existing sessions stay connected)
systemctl restart sshd
echo "  ✓ SSH hardened (root login disabled, password auth disabled)"
echo "  ⚠️  Verify you can log in as ${DEPLOY_USER} before closing this session!"

# ─── 4. Configure firewall ───────────────────────────────────────────────────
echo ""
echo "[4/7] Configuring UFW firewall..."

# Reset to defaults (safe since we're setting explicit rules)
ufw --force reset > /dev/null

ufw default deny incoming   # block everything by default
ufw default allow outgoing  # allow outbound (for apt, docker pulls, etc.)

ufw allow 22/tcp   comment "SSH"
ufw allow 80/tcp   comment "HTTP (needed for Certbot challenge)"
ufw allow 443/tcp  comment "HTTPS"

# NOTE: Do NOT open 5432 (Postgres) or 6379 (Redis) —
# they should only be reachable via Docker internal networking

ufw --force enable
echo "  ✓ Firewall configured: 22, 80, 443 open; all else blocked"
ufw status

# ─── 5. Install Docker ───────────────────────────────────────────────────────
echo ""
echo "[5/7] Installing Docker..."

if command -v docker &>/dev/null; then
  echo "  → Docker already installed: $(docker --version)"
else
  # Official Docker install method (from docs.docker.com)
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
    | gpg --dearmor -o /etc/apt/keyrings/docker.gpg
  chmod a+r /etc/apt/keyrings/docker.gpg

  echo \
    "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
    https://download.docker.com/linux/ubuntu \
    $(lsb_release -cs) stable" \
    > /etc/apt/sources.list.d/docker.list

  apt-get update -qq
  apt-get install -y -qq \
    docker-ce \
    docker-ce-cli \
    containerd.io \
    docker-buildx-plugin \
    docker-compose-plugin

  systemctl enable docker
  systemctl start docker
  echo "  ✓ Docker installed: $(docker --version)"
fi

# ─── 6. Add deploy user to docker group ─────────────────────────────────────
echo ""
echo "[6/7] Adding ${DEPLOY_USER} to docker group..."
usermod -aG docker "${DEPLOY_USER}"
echo "  ✓ ${DEPLOY_USER} added to docker group"
echo "  ⚠️  Deploy user must log out and back in for group change to take effect"

# ─── 7. Create app directory ─────────────────────────────────────────────────
echo ""
echo "[7/7] Creating application directory..."

APP_DIR="/opt/app"
mkdir -p "${APP_DIR}"
chown "${DEPLOY_USER}:${DEPLOY_USER}" "${APP_DIR}"
echo "  ✓ App directory created at ${APP_DIR}"

# ─── Done ─────────────────────────────────────────────────────────────────────
echo ""
echo "==================================================================="
echo " ✅ Server setup complete!"
echo "==================================================================="
echo ""
echo " Next steps:"
echo " 1. From your LOCAL machine, test SSH access:"
echo "    ssh ${DEPLOY_USER}@$(hostname -I | awk '{print $1}')"
echo ""
echo " 2. Verify Docker works (after deploy user logs out/in):"
echo "    docker run --rm hello-world"
echo ""
echo " 3. Set up Nginx (see nginx/008_reverse_proxy_fastapi)"
echo " 4. Configure SSL  (see ssl_https/009_certbot_letsencrypt)"
echo " 5. Add deploy SSH key to GitHub Actions secrets"
echo ""
echo " ⚠️  IMPORTANT: Test SSH key access before closing this root session!"
echo "==================================================================="
