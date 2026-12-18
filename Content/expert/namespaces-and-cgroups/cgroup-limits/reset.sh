set -euo pipefail
# Forget the counter baselines (the setups record new ones) and stop anything left running.
rm -f /var/lib/linuxcourse/namespaces-and-cgroups/limits-pids /var/lib/linuxcourse/namespaces-and-cgroups/limits-oom /var/lib/linuxcourse/namespaces-and-cgroups/limits-throttled
pkill -KILL -u learner -f 'sleep 30' 2>/dev/null || true
pkill -KILL -u learner -f 'while :; do :; done' 2>/dev/null || true
sleep 0.2
