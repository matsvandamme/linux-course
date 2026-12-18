set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace reverse-proxy
ws=$LEARNER_HOME/lessons/reverse-proxy

# The backend: a tiny Python HTTP server that answers with the request it received.
cat > "$ws/backend.py" <<'PY'
#!/usr/bin/env python3
"""A tiny HTTP backend for the reverse-proxy lesson.

It answers every GET with a few lines describing the request it received,
so you can see what nginx passes along. /slow waits 3 seconds first.
Run it as: python3 backend.py PORT
"""
import sys
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        if self.path.startswith("/slow"):
            time.sleep(3)
        # The path exactly as it arrived (http.server tidies self.path up).
        raw_path = self.requestline.split(" ")[1]
        lines = [
            f"backend on port {self.server.server_port} received:",
            f"  path: {raw_path}",
            f"  Host: {self.headers.get('Host', '(none)')}",
            f"  X-Forwarded-For: {self.headers.get('X-Forwarded-For', '(none)')}",
        ]
        body = ("\n".join(lines) + "\n").encode()
        try:
            self.send_response(200)
            self.send_header("Content-Type", "text/plain; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
        except (BrokenPipeError, ConnectionResetError):
            pass  # the client (nginx) gave up waiting

    def log_message(self, format, *args):
        pass  # stay quiet


port = int(sys.argv[1]) if len(sys.argv) > 1 else 9280
ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
PY
chown learner:learner "$ws/backend.py"

# A demonstration proxy the lesson installs on port 8281. Kept if the learner edited it.
if [ ! -f "$ws/demo.conf" ]; then
    cat > "$ws/demo.conf" <<'CONF'
# Demonstration reverse proxy for the "Reverse proxy" lesson, on port 8281.
upstream ns_demo {
    server 127.0.0.1:9280;
}

server {
    listen 8281;

    # No URI after the address: the request URI is passed on unchanged.
    location /plain/ {
        proxy_pass http://127.0.0.1:9280;
    }

    # A URI ("/") after the address: it replaces the matched prefix /stripped/.
    location /stripped/ {
        proxy_pass http://127.0.0.1:9280/;
    }

    # Through an upstream group: the default Host header becomes the group's name.
    location /grouped/ {
        proxy_pass http://ns_demo;
    }

    # Nothing listens on port 9299: expect 502 Bad Gateway.
    location /down/ {
        proxy_pass http://127.0.0.1:9299;
    }

    # The backend takes 3 seconds to answer /slow, but nginx waits only 1: expect 504.
    location /slow {
        proxy_pass http://127.0.0.1:9280;
        proxy_read_timeout 1s;
    }
}
CONF
    chown learner:learner "$ws/demo.conf"
fi

# Start the backend on 127.0.0.1:9280 as the learner, unless it already answers.
if ! curl -s -o /dev/null --max-time 2 http://127.0.0.1:9280/; then
    runuser -u learner -- setsid python3 "$ws/backend.py" 9280 </dev/null >/dev/null 2>&1 &
    for _ in $(seq 50); do
        curl -s -o /dev/null --max-time 1 http://127.0.0.1:9280/ && break
        sleep 0.2
    done
fi
curl -s -o /dev/null --max-time 2 http://127.0.0.1:9280/
