set -euo pipefail
renice -n 10 -p "$(pgrep -o -u learner -x nightly-report)"
