set -euo pipefail
ws=/home/learner/lessons/web-server

sudo install -d /var/www/ns-site /var/www/ns-manual
sudo cp -r "$ws/site/." /var/www/ns-site/
sudo cp -r "$ws/manual/." /var/www/ns-manual/

sudo tee /etc/nginx/sites-available/ns-site >/dev/null <<'CONF'
server {
    listen 8180;
    server_name localhost;

    root /var/www/ns-site;
    index index.html;

    access_log /var/log/nginx/ns-site.access.log;
    error_log  /var/log/nginx/ns-site.error.log;

    location / {
        try_files $uri $uri/ =404;
    }

    location /manual/ {
        alias /var/www/ns-manual/;
    }
}
CONF
sudo ln -sf /etc/nginx/sites-available/ns-site /etc/nginx/sites-enabled/ns-site

sudo nginx -t 2>/dev/null
if pgrep -x nginx >/dev/null; then sudo nginx -s reload 2>/dev/null; else sudo nginx; fi
for _ in $(seq 50); do
    curl -s -o /dev/null --max-time 1 "http://127.0.0.1:8180/?solution" || true
    sudo grep -F 'GET /?solution' /var/log/nginx/ns-site.access.log >/dev/null 2>&1 && exit 0
    sleep 0.2
done
exit 1
