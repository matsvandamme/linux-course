set -euo pipefail
# Stop every process this lesson's setups started: they all run programs from the lesson's bin folder.
pkill -KILL -u learner -f '/home/learner/lessons/virtual-memory/bin/' 2>/dev/null || true
rm -f /var/lib/linuxcourse/pi-virtual-memory-reserve
sleep 0.3
