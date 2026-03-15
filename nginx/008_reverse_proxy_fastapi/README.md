# Nginx Reverse Proxy for FastAPI

## 🎬 Scenario
Your FastAPI app is running in a Docker container on port 8000. You try to access it at `http://yourdomain.com` and get "connection refused" because browsers go to port 80, not 8000. Even if you opened port 8000 on the firewall, your app would be served without HTTPS, without compression, and with no ability to add rate limiting or serve static files. Nginx sits in front of your app on port 80 (and later 443 for SSL) and forwards requests to your container — that's a reverse proxy, and it's how every production web app is served.

## 🎯 What You'll Build
An `nginx.conf` that listens on port 80, proxies requests to your FastAPI container at `localhost:8000`, sets proper headers for IP forwarding, configures timeouts, and is ready to have HTTPS added by Certbot.

## 📋 Prerequisites
- VPS set up with the script from `vps_setup/007_initial_server_setup`
- Your FastAPI app running in Docker on port 8000 (`docker compose up -d`)
- A domain name pointed at your server's IP (A record set up)
- Nginx installed: `sudo apt-get install nginx -y`

## 🔬 How It Works

**`proxy_pass http://localhost:8000`** — this is the core directive. Every request that hits Nginx on port 80 is forwarded to your FastAPI container. The client (browser) never connects directly to FastAPI — it only talks to Nginx.

**`proxy_set_header X-Forwarded-For $remote_addr`** — without this, your FastAPI app sees every request coming from `127.0.0.1` (Nginx itself). Your access logs become useless. With this header, the real client IP is passed through. In FastAPI, access it via `request.headers.get("X-Forwarded-For")` or configure `TrustedHostMiddleware`.

**`proxy_set_header Host $host`** — tells FastAPI the original hostname the request came in on. Important for apps that construct absolute URLs (OAuth redirects, email confirmation links, etc.).

**`proxy_read_timeout 300s`** — if your app does long-running operations (file uploads, ML inference), increase this. Default is 60s. After the timeout, Nginx returns 504 Gateway Timeout.

**`client_max_body_size 20M`** — Nginx enforces its own upload size limit before the request even reaches your app. Default is 1MB. If users upload files, increase this. A 413 error with no explanation is a frustrating bug to track down.

**`location /static/`** — serve static files (images, CSS, JS) directly from Nginx, bypassing FastAPI entirely. Nginx serves files ~10x faster than Python for static assets. Map this to your Docker volume or a local path.

## 💻 The Files

### `nginx.conf`
Drop this into `/etc/nginx/sites-available/yourdomain.com` and symlink to `sites-enabled/`.

## 🚀 How to Use It

```bash
# 1. Copy the config to your server (replace YOUR_SERVER_IP)
scp nginx/008_reverse_proxy_fastapi/nginx.conf \
    deploy@YOUR_SERVER_IP:/tmp/nginx-app.conf

# 2. SSH into your server
ssh deploy@YOUR_SERVER_IP

# 3. Install Nginx if not already installed
sudo apt-get install -y nginx

# 4. Move config to sites-available (replace yourdomain.com with your domain)
sudo cp /tmp/nginx-app.conf /etc/nginx/sites-available/yourdomain.com

# 5. Edit the config to set your domain name
sudo nano /etc/nginx/sites-available/yourdomain.com
# Change: server_name yourdomain.com www.yourdomain.com;
# To:     server_name YOUR_ACTUAL_DOMAIN.COM www.YOUR_ACTUAL_DOMAIN.COM;

# 6. Enable the site by symlinking to sites-enabled
sudo ln -sf /etc/nginx/sites-available/yourdomain.com \
           /etc/nginx/sites-enabled/yourdomain.com

# 7. Remove the default site (it takes port 80 and blocks your config)
sudo rm -f /etc/nginx/sites-enabled/default

# 8. Test the config syntax — ALWAYS do this before reloading
sudo nginx -t
# Expected output: "nginx: configuration file ... syntax is ok"
# Expected output: "nginx: configuration file ... test is successful"

# 9. Reload Nginx (zero downtime — existing connections finish naturally)
sudo systemctl reload nginx

# 10. Test
curl http://yourdomain.com/health
# Should return your FastAPI health endpoint response
```

## ⚠️ Common Mistakes & Pitfalls

1. **Reloading without testing first** — `nginx -t` takes 1 second and can save you from a config syntax error that takes your entire site down. Always run it before `systemctl reload nginx`. Make it a habit.

2. **Forgetting `proxy_set_header Host`** — FastAPI apps using absolute URL generation (OAuth callbacks, email links) will generate URLs pointing to `localhost:8000` instead of your domain. The `Host` header must pass through.

3. **Not removing the default site** — Ubuntu's Nginx comes with a default config in `sites-enabled/default` that catches all requests on port 80. If you don't remove it, your config never gets used and you see the default Nginx welcome page instead.

4. **`client_max_body_size` too low** — users get a confusing 413 error when uploading files. The error comes from Nginx, not your app, so your app's own error handling never fires. Set this based on your app's actual upload limits.

## 🔒 Security Considerations
- Add `server_tokens off` to hide the Nginx version number from error pages and headers (reduces information disclosure)
- Consider adding rate limiting: `limit_req_zone $binary_remote_addr zone=api:10m rate=10r/s;` to block abuse
- The FastAPI port (8000) should NOT be open in UFW — all traffic must go through Nginx

## 🔗 Related Concepts
- `vps_setup/007_initial_server_setup` — prerequisite: sets up the server this runs on
- `ssl_https/009_certbot_letsencrypt` — add HTTPS to this config with Certbot
- `docker_compose/003_fastapi_postgres_redis` — the Docker stack this config proxies to

## 📈 What to Add Next
After adding SSL (concept 009), add `gzip` compression to Nginx to reduce response sizes by 60-80% for JSON API responses — a one-block addition that significantly improves API performance for mobile clients.
