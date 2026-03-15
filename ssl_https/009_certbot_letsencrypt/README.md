# HTTPS with Let's Encrypt and Certbot

## 🎬 Scenario
Your app is live at `http://yourdomain.com` but browsers are showing a "Not Secure" warning and your users are nervous. Any login credentials or API keys sent over HTTP are visible in plain text to anyone on the same network. You need HTTPS. Let's Encrypt gives you a free, trusted SSL certificate, and Certbot automates the entire process — issuing the cert, configuring Nginx, setting up auto-renewal — in under 5 minutes. After running this script, your site is HTTPS-only, permanently.

## 🎯 What You'll Build
A `certbot-setup.sh` script that installs Certbot, issues a Let's Encrypt certificate for your domain, configures Nginx for HTTPS with HTTP→HTTPS redirect, and sets up automatic renewal via a cron job.

## 📋 Prerequisites
- VPS with Ubuntu 22.04 (from `vps_setup/007_initial_server_setup`)
- Nginx configured and running (from `nginx/008_reverse_proxy_fastapi`)
- Your domain's A record pointing to your server's IP (check with `dig yourdomain.com +short`)
- Port 80 and 443 open in UFW (the setup script handles this)
- The actual domain must be live — Let's Encrypt makes an HTTP request to verify ownership

## 🔬 How It Works

**HTTP-01 challenge** — Let's Encrypt's most common method to prove you own a domain. Certbot creates a temporary file at `http://yourdomain.com/.well-known/acme-challenge/{token}`. Let's Encrypt's servers fetch that file over the internet. If they can fetch it, they know you control the server for that domain, so they issue the certificate. This is why port 80 must be open and your domain must resolve to your server.

**`certbot --nginx`** — the Nginx plugin is the magic here. Certbot doesn't just issue the certificate — it actually edits your `nginx.conf` to add the SSL configuration and HTTP→HTTPS redirect automatically. It knows the Nginx config format.

**Auto-renewal** — Let's Encrypt certificates expire after 90 days. This is intentional (forces automation, reduces damage from compromised certs). Certbot installs a systemd timer that runs `certbot renew` twice daily. It only actually renews when the cert is within 30 days of expiry. `--deploy-hook "systemctl reload nginx"` ensures Nginx reloads after renewal to pick up the new cert.

**`--no-eff-email --agree-tos`** — these flags suppress interactive prompts for unattended/scripted runs. `--email` is required for expiry notifications (Let's Encrypt emails you before certs expire — useful as a backup alert).

**`--redirect`** — automatically adds the HTTP→HTTPS redirect to your Nginx config. Without this, your site still serves on both HTTP and HTTPS. Most users never type `https://`, so you need the redirect to ensure they always land on the secure version.

## 💻 The Files

### `certbot-setup.sh`
Run this once on your server after Nginx is configured. It handles everything.

## 🚀 How to Use It

```bash
# 1. Copy the script to your server
scp ssl_https/009_certbot_letsencrypt/certbot-setup.sh \
    deploy@YOUR_SERVER_IP:/tmp/certbot-setup.sh

# 2. SSH into your server
ssh deploy@YOUR_SERVER_IP

# 3. Edit the script with your actual values
nano /tmp/certbot-setup.sh
# Set DOMAIN=yourdomain.com
# Set EMAIL=your@email.com
# Set NGINX_CONF name to match your config

# 4. Run the script
chmod +x /tmp/certbot-setup.sh
sudo /tmp/certbot-setup.sh

# 5. Test HTTPS
curl https://yourdomain.com/health
# Should return your API response over HTTPS

# 6. Verify the redirect works
curl -I http://yourdomain.com
# Should return: HTTP/1.1 301 Moved Permanently
# With Location: https://yourdomain.com/

# 7. Check certificate details
sudo certbot certificates
# Shows: Certificate Name, Domains, Expiry Date, Certificate Path

# 8. Test auto-renewal (dry run — doesn't actually renew)
sudo certbot renew --dry-run
# Should output "Congratulations, all simulated renewals succeeded"
```

After running, your Nginx config will be automatically updated to look like:
```nginx
server {
    listen 443 ssl;
    ssl_certificate /etc/letsencrypt/live/yourdomain.com/fullchain.pem;
    ssl_certificate_key /etc/letsencrypt/live/yourdomain.com/privkey.pem;
    include /etc/letsencrypt/options-ssl-nginx.conf;
    ssl_dhparam /etc/letsencrypt/ssl-dhparams.pem;
    ...
}

server {
    listen 80;
    server_name yourdomain.com;
    return 301 https://$host$request_uri;  # ← Certbot adds this redirect
}
```

## ⚠️ Common Mistakes & Pitfalls

1. **Domain A record not yet propagated** — you update the A record and immediately run Certbot. DNS changes take up to 48 hours to propagate (though usually minutes with low TTL). Let's Encrypt's validation will fail if the domain doesn't resolve to your server yet. Check with `dig yourdomain.com +short` first.

2. **Port 80 blocked by firewall** — Certbot's HTTP challenge needs port 80. Even if you plan to force HTTPS, port 80 must be open temporarily. Don't close port 80 after getting your cert — Certbot's renewal also uses HTTP challenge by default.

3. **Rate limits** — Let's Encrypt limits you to 5 certificate issuances per domain per week. If you make mistakes and retry repeatedly, you'll hit this limit and be blocked for a week. Use `--staging` flag to test first (issues a non-trusted cert, no rate limits).

4. **Nginx config syntax error before running Certbot** — Certbot edits your Nginx config. If the config already has a syntax error, Certbot will fail partway through and leave your config in a broken state. Always run `nginx -t` before running Certbot.

## 🔒 Security Considerations
- Let's Encrypt certs are trusted by all major browsers — they're as trusted as paid certs
- `options-ssl-nginx.conf` (included by Certbot) enforces modern TLS protocols only — TLS 1.2 and 1.3, no SSLv3/TLS 1.0
- Test your SSL configuration at ssllabs.com/ssltest — aim for A or A+ rating
- Your private key is at `/etc/letsencrypt/live/yourdomain.com/privkey.pem` — it's root-readable only. Don't expose it.

## 🔗 Related Concepts
- `nginx/008_reverse_proxy_fastapi` — prerequisite: the Nginx config Certbot modifies
- `vps_setup/007_initial_server_setup` — prerequisite: server and firewall setup
- `docker_compose/003_fastapi_postgres_redis` — the app stack being served via HTTPS

## 📈 What to Add Next
Add HSTS (HTTP Strict Transport Security) to tell browsers to always use HTTPS for your domain, even before they receive a redirect: `add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;` in your Nginx HTTPS server block.
