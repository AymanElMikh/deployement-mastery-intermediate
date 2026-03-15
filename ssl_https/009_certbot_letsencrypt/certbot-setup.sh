#!/bin/bash
# ─────────────────────────────────────────────────────────────────────────────
# Certbot + Let's Encrypt Setup Script
# Run as root (or with sudo) on your server.
# Prerequisite: Nginx must be installed and configured (008_reverse_proxy_fastapi)
# ─────────────────────────────────────────────────────────────────────────────
set -euo pipefail

# ─── CONFIGURATION ────────────────────────────────────────────────────────────
# Edit these before running:

DOMAIN="yourdomain.com"        # your primary domain
WWW_DOMAIN="www.yourdomain.com"  # www subdomain (leave empty if not needed)
EMAIL="you@yourdomain.com"     # your email for expiry notifications from Let's Encrypt
NGINX_CONF="yourdomain.com"    # name of your config in /etc/nginx/sites-available/

# ─────────────────────────────────────────────────────────────────────────────

echo "==================================================================="
echo " Let's Encrypt SSL Setup"
echo " Domain:  ${DOMAIN}"
echo " Email:   ${EMAIL}"
echo "==================================================================="

# ─── Preflight checks ─────────────────────────────────────────────────────────
echo ""
echo "[preflight] Checking prerequisites..."

# Check Nginx is running
if ! systemctl is-active --quiet nginx; then
  echo "  ✗ Nginx is not running. Start it first: sudo systemctl start nginx"
  exit 1
fi
echo "  ✓ Nginx is running"

# Check Nginx config is valid
if ! nginx -t 2>/dev/null; then
  echo "  ✗ Nginx config has errors. Fix with: sudo nginx -t"
  exit 1
fi
echo "  ✓ Nginx config is valid"

# Check domain resolves to this server
SERVER_IP=$(curl -s https://ifconfig.me 2>/dev/null || hostname -I | awk '{print $1}')
DOMAIN_IP=$(dig +short "${DOMAIN}" 2>/dev/null | tail -1)

if [[ "${SERVER_IP}" != "${DOMAIN_IP}" ]]; then
  echo "  ⚠️  WARNING: ${DOMAIN} resolves to ${DOMAIN_IP}, but this server's IP is ${SERVER_IP}"
  echo "      Let's Encrypt validation will FAIL if the domain doesn't point here."
  echo "      Update your DNS A record and wait for propagation, then re-run."
  echo ""
  read -rp "  Continue anyway? (y/N): " CONFIRM
  [[ "${CONFIRM}" == "y" || "${CONFIRM}" == "Y" ]] || exit 1
else
  echo "  ✓ DNS: ${DOMAIN} → ${SERVER_IP} (matches this server)"
fi

# Check port 80 is accessible (needed for HTTP-01 challenge)
if ! ss -tlnp | grep -q ':80 '; then
  echo "  ✗ Nothing listening on port 80. Nginx must be running on port 80."
  exit 1
fi
echo "  ✓ Port 80 is open and listening"

# ─── Install Certbot ──────────────────────────────────────────────────────────
echo ""
echo "[1/3] Installing Certbot and Nginx plugin..."

if command -v certbot &>/dev/null; then
  echo "  → Certbot already installed: $(certbot --version 2>&1)"
else
  apt-get update -qq
  apt-get install -y -qq certbot python3-certbot-nginx
  echo "  ✓ Certbot installed"
fi

# ─── Issue certificate ────────────────────────────────────────────────────────
echo ""
echo "[2/3] Requesting SSL certificate from Let's Encrypt..."
echo "      This makes an outbound HTTP request — ensure port 80 is open."

# Build domain arguments
DOMAIN_ARGS="-d ${DOMAIN}"
if [[ -n "${WWW_DOMAIN}" ]]; then
  DOMAIN_ARGS="${DOMAIN_ARGS} -d ${WWW_DOMAIN}"
fi

# --nginx:       use the Nginx plugin (auto-configures Nginx)
# --redirect:    add HTTP→HTTPS redirect to Nginx config
# --agree-tos:   agree to Let's Encrypt Terms of Service
# --no-eff-email: don't sign up for EFF newsletter
# --email:       your email for expiry warnings
certbot --nginx \
  ${DOMAIN_ARGS} \
  --email "${EMAIL}" \
  --redirect \
  --agree-tos \
  --no-eff-email \
  --non-interactive

echo "  ✓ Certificate issued successfully"

# ─── Configure auto-renewal ───────────────────────────────────────────────────
echo ""
echo "[3/3] Configuring auto-renewal..."

# Certbot installs a systemd timer by default. Verify it's enabled:
if systemctl is-enabled --quiet certbot.timer 2>/dev/null; then
  echo "  ✓ Systemd certbot.timer is enabled (runs twice daily)"
else
  # Fallback: add a cron job if systemd timer isn't available
  CRON_LINE="0 3 * * * root certbot renew --quiet --deploy-hook 'systemctl reload nginx'"
  if ! crontab -l 2>/dev/null | grep -q "certbot renew"; then
    (crontab -l 2>/dev/null; echo "${CRON_LINE}") | crontab -
    echo "  ✓ Cron job added: certbot renew runs daily at 3am"
  else
    echo "  → Certbot renewal cron already exists"
  fi
fi

# Test that renewal works (dry run — doesn't actually renew)
echo "  → Testing renewal process (dry run)..."
certbot renew --dry-run --quiet && echo "  ✓ Renewal dry run succeeded"

# ─── Final verification ───────────────────────────────────────────────────────
echo ""
echo "==================================================================="
echo " ✅ SSL Setup Complete!"
echo "==================================================================="
echo ""
echo " Certificate details:"
certbot certificates 2>/dev/null || true
echo ""
echo " Test your setup:"
echo "   curl https://${DOMAIN}/health"
echo "   curl -I http://${DOMAIN}  ← should show 301 redirect to HTTPS"
echo ""
echo " Test SSL grade:"
echo "   https://www.ssllabs.com/ssltest/analyze.html?d=${DOMAIN}"
echo ""
echo " Renewal test:"
echo "   sudo certbot renew --dry-run"
echo "==================================================================="
