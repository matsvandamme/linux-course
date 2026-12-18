set -euo pipefail
# Undo everything this lesson put outside the workspace: the backend process, the
# ns-proxy server block, the installed demo proxy, and the running nginx.
pkill -f 'lessons/reverse-proxy/backend.py' || true
rm -f /etc/nginx/sites-enabled/ns-proxy /etc/nginx/sites-available/ns-proxy
rm -f /etc/nginx/conf.d/ns-proxy-demo.conf

# Stop nginx with signals rather than `nginx -s stop`, which refuses to run when the
# configuration has an error.
if pgrep -x nginx >/dev/null; then
    pkill -TERM -x nginx || true
    for _ in $(seq 50); do pgrep -x nginx >/dev/null || break; sleep 0.1; done
    pkill -KILL -x nginx || true
fi
rm -f /run/nginx.pid
for _ in $(seq 30); do pgrep -f 'lessons/reverse-proxy/backend.py' >/dev/null || break; sleep 0.1; done
