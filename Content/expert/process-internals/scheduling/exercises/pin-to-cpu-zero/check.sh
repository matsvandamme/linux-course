set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

pid=$(pgrep -o -u "$LEARNER" -x pi-roamer)
[ -n "$pid" ] || fail "pi-roamer isn't running any more. Use Reset Lesson to start it again."
list=$(awk '/^Cpus_allowed_list:/ { print $2 }' "/proc/$pid/status")
[ "$list" = 0 ] && pass "pi-roamer is pinned to CPU 0: its Cpus_allowed_list is 0, and the scheduler will never run it anywhere else."
case $list in
    0-*|0,*|*,0|*,0,*) fail "pi-roamer may still run on CPUs $list. Narrow that down to CPU 0 alone, while it keeps running." ;;
    *-*|*,*) fail "pi-roamer may run on CPUs $list. Restrict it to CPU 0 alone, while it keeps running." ;;
    *) fail "pi-roamer is restricted to CPU $list, but the task is CPU 0. CPUs are numbered from 0." ;;
esac
