set -euo pipefail
# Stop the busy processes the learner started for the load-average exercise.
pkill -u learner -x yes || true
pkill -u learner -x stress-ng || true
