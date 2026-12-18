set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
report=$LEARNER_HOME/lessons/method/report.txt
record=/var/lib/linuxcourse/pf-method-roles

[ -f "$record" ] || fail "The workers aren't set up. Use Reset Lesson to start them."
[ -f "$report" ] || fail "Write your findings to ~/lessons/method/report.txt, one line each: cpu: PID, io: PID and idle: PID."

wrong=()
missing=()
for role in cpu io idle; do
    want=$(awk -v r="$role" '$1 == r { print $2 }' "$record")
    got=$(awk -v r="$role" 'tolower($0) ~ "^[ \t]*" r "[ \t]*[:=]" { if (match($0, /[0-9]+/)) { print substr($0, RSTART, RLENGTH); exit } }' "$report")
    if [ -z "$got" ]; then
        missing+=("$role")
    elif [ "$got" != "$want" ]; then
        wrong+=("$role")
    fi
done

if [ ${#missing[@]} -gt 0 ]; then
    fail "report.txt has no PID for: ${missing[*]}. Use one line per role, for example \"cpu: 1234\"."
fi
if [ ${#wrong[@]} -gt 0 ]; then
    fail "Not right yet for: ${wrong[*]}. Measure each worker over a few seconds: CPU time, bytes written and state tell them apart."
fi
pkill -KILL -u "$LEARNER" -f "$LEARNER_HOME/lessons/method/bin/" 2>/dev/null
rm -f "$LEARNER_HOME"/lessons/method/spool-*.dat
pass "All three identified. The workers have been stopped so they don't keep burning your CPU and disk; Reset Lesson starts them again."
