set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/extended-regex
orig=/var/lib/linuxcourse/text-processing/extended-regex-app.log
out=$ws/problems.txt

[ -f "$orig" ] || fail "The exercise isn't set up. Use Reset Lesson to create app.log."
[ -f "$out" ] || fail "There's no problems.txt in ~/lessons/extended-regex yet."

want=$(mktemp)
trap 'rm -f "$want"' EXIT
awk '$2 == "WARN" || $2 == "ERROR"' "$orig" > "$want"

cmp -s "$out" "$want" && pass "All $(wc -l < "$want") WARN and ERROR lines, and none that merely mention those words."
[ -s "$out" ] || fail "problems.txt is empty. Try your pattern with grep -E on app.log first."

extra=$(grep -vxF -f "$want" "$out" 2>/dev/null | head -n 1)
missing=$(grep -vxF -f "$out" "$want" 2>/dev/null | head -n 1)
[ -n "$extra" ] && fail "problems.txt includes \"$extra\". Its level isn't WARN or ERROR: anchor the alternation to the level field."
[ -n "$missing" ] && fail "problems.txt is missing \"$missing\". Check that both alternatives are inside the group."
fail "problems.txt has the right lines, but not once each in the order of app.log. Write grep's output straight to the file."
