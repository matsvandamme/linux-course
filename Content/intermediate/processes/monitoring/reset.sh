set -euo pipefail
# Stop every process this lesson's setups started: they all run programs from the lesson's bin folder.
pkill -KILL -u learner -f '/home/learner/lessons/monitoring/bin/' 2>/dev/null || true
rm -f /var/lib/linuxcourse/processes-monitoring-holder
sleep 0.2
