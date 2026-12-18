set -euo pipefail
# Stop the worker the busy-writer setup started; everything else lives in the workspace.
pkill -u learner -f /home/learner/lessons/logrotate/worker/writer.sh || true
