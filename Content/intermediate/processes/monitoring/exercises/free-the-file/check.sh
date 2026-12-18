set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
report=$LEARNER_HOME/lessons/monitoring/report.csv
record=/var/lib/linuxcourse/processes-monitoring-holder

[ -f "$record" ] || fail "The workers aren't set up. Use Reset Lesson to start them."
holder=$(cat "$record")
workers=$(pgrep -c -u "$LEARNER" -x worker)
# Open files of the learner's processes are only visible to the learner here, so ask lsof as the learner.
users=$(runuser -u "$LEARNER" -- lsof -t -- "$report" 2>/dev/null | wc -l)

holder_alive=no
[ "$(cat "/proc/$holder/comm" 2>/dev/null)" = worker ] && holder_alive=yes

if [ "$holder_alive" = yes ] || [ "$users" -gt 0 ]; then
    [ "$workers" -lt 3 ] && fail "You stopped a worker, but not the one that has report.csv open. Use Reset Lesson and ask lsof which one it is."
    fail "report.csv is still open in one of the three workers. Find out which one before you stop anything."
fi
[ "$workers" -eq 2 ] && pass "report.csv is free, and the two innocent workers are still running. lsof read that from /proc/<pid>/fd."
[ "$workers" -lt 2 ] && fail "report.csv is free, but you also stopped workers that never touched it. Use Reset Lesson and stop only the one lsof names."
fail "report.csv is free. Something unexpected happened to the other workers: use Reset Lesson and try again."
