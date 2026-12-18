set -euo pipefail
# Simulate a terminal whose shell walked into the folder holding treasure.txt.
source /usr/local/lib/linuxcourse/checklib.sh
treasure=$(find /home/learner/lessons/navigation/maze -name treasure.txt -print -quit)
[ -n "$treasure" ]
simulate_terminal_in "$(dirname "$treasure")"
