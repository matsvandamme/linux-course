set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
prog=$LEARNER_HOME/lessons/strace/bin/pf-report
[ -x "$prog" ] || fail "The program is missing. Use Reset Lesson to rebuild it."

out=$(cd "$LEARNER_HOME" && runuser -u "$LEARNER" -- "$prog" 2>&1)
status=$?
if [ "$status" -eq 0 ]; then
    pass "pf-report runs. The program never said where it looked: strace did."
fi
fail "pf-report still fails (it says: $out). Trace it with strace and look at the last failed call before the error message."
