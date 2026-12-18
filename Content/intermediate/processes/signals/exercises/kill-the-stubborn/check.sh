set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

pid=$(pgrep -o -u "$LEARNER" -x stubborn)
[ -z "$pid" ] && pass "stubborn is gone. It ignored HUP, INT, QUIT and TERM, but nothing can ignore SIGKILL."
fail "stubborn (PID $pid) is still running. Look at the SigIgn line in /proc/$pid/status: which signals is it ignoring?"
