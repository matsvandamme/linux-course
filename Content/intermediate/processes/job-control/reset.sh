set -euo pipefail
# Stop the jobs this lesson asks you to start (stopped ones included: SIGKILL works on them too).
pkill -KILL -u learner -x ticker 2>/dev/null || true
pkill -KILL -u learner -x fetcher 2>/dev/null || true
pkill -KILL -u learner -x keeper 2>/dev/null || true
sleep 0.2
