set -euo pipefail
# Undo everything this lesson put outside the workspace: the ns-tls server block and the
# running nginx. Keys and certificates live in the workspace, which Reset Lesson deletes.
rm -f /etc/nginx/sites-enabled/ns-tls /etc/nginx/sites-available/ns-tls

# Stop nginx with signals rather than `nginx -s stop`, which refuses to run when the
# configuration has an error.
if pgrep -x nginx >/dev/null; then
    pkill -TERM -x nginx || true
    for _ in $(seq 50); do pgrep -x nginx >/dev/null || break; sleep 0.1; done
    pkill -KILL -x nginx || true
fi
rm -f /run/nginx.pid
