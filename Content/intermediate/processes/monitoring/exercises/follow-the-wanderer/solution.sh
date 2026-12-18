set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
pid=$(pgrep -o -u learner -x wanderer)
simulate_terminal_in "$(readlink "/proc/$pid/cwd")"
