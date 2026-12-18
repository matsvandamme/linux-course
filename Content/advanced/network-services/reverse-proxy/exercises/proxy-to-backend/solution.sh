set -euo pipefail
sudo tee /etc/nginx/sites-available/ns-proxy >/dev/null <<'CONF'
upstream ns_backend {
    server 127.0.0.1:9280;
}

server {
    listen 8280;

    location / {
        proxy_pass http://ns_backend;
    }
}
CONF
sudo ln -sf /etc/nginx/sites-available/ns-proxy /etc/nginx/sites-enabled/ns-proxy

sudo nginx -t 2>/dev/null
if pgrep -x nginx >/dev/null; then sudo nginx -s reload 2>/dev/null; else sudo nginx; fi
for _ in $(seq 50); do
    curl -s --max-time 1 http://127.0.0.1:8280/hello | grep -F 'path: /hello' >/dev/null && exit 0
    sleep 0.2
done
exit 1
