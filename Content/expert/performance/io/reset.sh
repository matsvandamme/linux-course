set -euo pipefail
# Stop any fio the learner left running. Everything else this lesson creates lives in the workspace.
pkill -KILL -u learner -x fio 2>/dev/null || true
sleep 0.2
