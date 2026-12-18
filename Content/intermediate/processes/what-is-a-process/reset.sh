set -euo pipefail
# Stop every process this lesson's setups started. They all run programs from the lesson's bin folder.
pkill -KILL -u learner -f '/home/learner/lessons/what-is-a-process/bin/' 2>/dev/null || true
sleep 0.2
