set -euo pipefail
# Stop anything this lesson started (the spawner and the learner's own test programs run from the
# lesson's bin folder), and forget the spawner's random answer: the rerun setup builds a new one.
pkill -KILL -u learner -f '/home/learner/lessons/fork-and-exec/bin/' 2>/dev/null || true
rm -f /var/lib/linuxcourse/pi-fork-and-exec-spawner
sleep 0.2
