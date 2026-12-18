set -euo pipefail
taskset -cp 0 "$(pgrep -o -u learner -x pi-roamer)" >/dev/null
