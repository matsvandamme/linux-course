set -euo pipefail
# Undo everything this lesson put outside the workspace: the ns-site server block, the
# published copies in /var/www, the lesson's log files, and the running nginx.
rm -f /etc/nginx/sites-enabled/ns-site /etc/nginx/sites-available/ns-site
rm -rf /var/www/ns-site /var/www/ns-manual
rm -f /var/log/nginx/ns-site.access.log /var/log/nginx/ns-site.error.log

# Stop nginx with signals rather than `nginx -s stop`, which refuses to run when the
# configuration has an error.
if pgrep -x nginx >/dev/null; then
    pkill -TERM -x nginx || true
    for _ in $(seq 50); do pgrep -x nginx >/dev/null || break; sleep 0.1; done
    pkill -KILL -x nginx || true
fi
rm -f /run/nginx.pid
