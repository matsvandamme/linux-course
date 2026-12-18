set -euo pipefail
# Stop the tickers this lesson started and forget their roles and the throttling baseline.
pkill -KILL -u learner -f '/home/learner/lessons/cpu-and-memory/bin/' 2>/dev/null || true
pkill -KILL -u learner -x stress-ng 2>/dev/null || true
rm -f /var/lib/linuxcourse/pf-cpumem-roles /var/lib/linuxcourse/pf-cpumem-role-* /var/lib/linuxcourse/pf-cpumem-throttle-baseline
sleep 0.3
