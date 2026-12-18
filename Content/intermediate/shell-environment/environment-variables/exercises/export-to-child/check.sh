set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
report=$LEARNER_HOME/lessons/environment-variables/report.txt

[ -f "$report" ] || fail "There's no report yet. Run ./report from ~/lessons/environment-variables."
line=$(head -n 1 "$report")
case $line in
    "COURSE_LEVEL=intermediate")
        pass "report received COURSE_LEVEL=intermediate. Exported variables travel to every program you start." ;;
    "COURSE_LEVEL is not in my environment")
        fail "report ran, but COURSE_LEVEL wasn't in its environment. A plain assignment makes a shell variable, and child processes don't see those." ;;
    COURSE_LEVEL=*)
        fail "report received ${line}, so the variable reached its environment. Now give COURSE_LEVEL the value intermediate and run report again." ;;
esac
fail "report.txt doesn't look like report wrote it. Run ./report again."
