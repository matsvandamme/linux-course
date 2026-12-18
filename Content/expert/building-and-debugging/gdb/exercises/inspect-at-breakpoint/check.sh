set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ans=$LEARNER_HOME/lessons/gdb/mixer/answer.txt
record=/var/lib/linuxcourse/bd-gdb-mixer

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
[ -f "$ans" ] || fail "There's no answer.txt in ~/lessons/gdb/mixer yet."
rec() { awk -F= -v k="$1" '$1 == k { print $2 }' "$record"; }
val() { awk -F: -v k="$1" '{ key = tolower($1); gsub(/[ \t]/, "", key) } key == k { v = $2; gsub(/[ \t\r]/, "", v); print v; exit }' "$ans"; }
[ -n "$(val state)" ] || fail "answer.txt has no \"state:\" line."
[ -n "$(val returns)" ] || fail "answer.txt has no \"returns:\" line."
[ "$(val state)" = "$(rec state)" ] || fail "The \"state:\" value isn't the argument that the $(rec call)th call to mix received. Stop at the call you want (a breakpoint plus ignore or continue N) and print the argument there."
[ "$(val returns)" = "$(rec returns)" ] || fail "The state is right, but \"returns:\" isn't what that call returned. gdb's finish command prints the returned value."
pass "That's the state mix() was called with on call number $(rec call), and the value it returned. You found it without adding a single printf to the program."
