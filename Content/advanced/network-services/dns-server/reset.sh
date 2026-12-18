set -euo pipefail
# Stop every dnsmasq this lesson started (the lab server and the forwarder) and remove
# their PID files. The configuration lives in the workspace, which Reset Lesson deletes.
pkill -TERM -x dnsmasq || true
for _ in $(seq 50); do pgrep -x dnsmasq >/dev/null || break; sleep 0.1; done
pkill -KILL -x dnsmasq || true
rm -f /run/dnsmasq.pid /run/ns-forwarder.pid
