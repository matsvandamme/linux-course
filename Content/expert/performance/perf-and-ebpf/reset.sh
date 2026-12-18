set -euo pipefail
# Stop the spinning program and forget the random values this lesson's setups recorded.
pkill -KILL -u learner -x pf-spin 2>/dev/null || true
rm -f /var/lib/linuxcourse/pf-perf-spin /var/lib/linuxcourse/pf-perf-run /var/lib/linuxcourse/pf-perf-probe.c
sleep 0.3
