set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/command-lists
report=$ws/report.txt
expected="== who ==
learner
== where ==
$(hostname)"

[ -e "$report" ] || fail "There's no report.txt in ~/lessons/command-lists yet."
content=$(cat "$report")
[ "$content" = "$expected" ] && pass "Four lines from four commands, through a single redirection on the { } group."
lines=$(wc -l < "$report")
[ "$lines" -lt 4 ] && fail "report.txt has only $lines line(s). Put all four commands inside { ...; } and redirect the group once; a > inside the group would overwrite."
[ "$lines" -gt 4 ] && fail "report.txt has $lines lines; it should have exactly four. Use > for the group, not >>, and run it once more."
fail "report.txt has four lines, but not the expected ones. Check the order and the exact header lines: == who == and == where ==."
