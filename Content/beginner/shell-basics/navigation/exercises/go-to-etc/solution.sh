set -euo pipefail
# The real exercise happens in the app's terminal; simulate a terminal whose shell moved into /etc.
source /usr/local/lib/linuxcourse/checklib.sh
simulate_terminal_in /etc
