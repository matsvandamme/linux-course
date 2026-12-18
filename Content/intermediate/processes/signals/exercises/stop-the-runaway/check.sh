set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
log=$LEARNER_HOME/lessons/signals/cruncher.log
record=/var/lib/linuxcourse/processes-signals-runaway

[ -f "$record" ] || fail "The crunchers aren't set up. Use Reset Lesson to start them."
runaway=$(cat "$record")
if [ "$(cat "/proc/$runaway/comm" 2>/dev/null)" = cruncher ]; then
    [ "$(pgrep -c -u "$LEARNER" -x cruncher)" -lt 3 ] && fail "You stopped a cruncher, but not the runaway: one is still using a whole CPU. Use Reset Lesson and let top tell you which."
    fail "One cruncher is still burning a whole CPU. Sort top by CPU to find it."
fi
[ "$(pgrep -c -u "$LEARNER" -x cruncher)" -lt 2 ] && fail "The runaway is gone, but so are other crunchers that were doing nothing wrong. Use Reset Lesson and stop only the busy one."
if grep -qx "cruncher $runaway ran out of time and gave up" "$log" 2>/dev/null; then
    fail "The runaway stopped by itself after 20 minutes, before you sent it a signal. Use Reset Lesson to start it again."
fi
if grep -qx "cruncher $runaway saved its work and stopped" "$log" 2>/dev/null; then
    pass "The runaway is gone, and it saved its work first: SIGTERM let it clean up."
fi
fail "The runaway is gone, but it never got to save its work. SIGKILL ends a process without warning. Use Reset Lesson and try the default signal."
