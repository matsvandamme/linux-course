set -euo pipefail
prlimit --pid "$(pgrep -o -u learner -x indexer)" --nofile=4096:
