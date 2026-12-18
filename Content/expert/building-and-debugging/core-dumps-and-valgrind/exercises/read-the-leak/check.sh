set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ans=$LEARNER_HOME/lessons/core-dumps-and-valgrind/leaky/lost.txt
record=/var/lib/linuxcourse/bd-core-leaky

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
[ -f "$ans" ] || fail "There's no lost.txt in ~/lessons/core-dumps-and-valgrind/leaky yet."
rec() { awk -F= -v k="$1" '$1 == k { print $2 }' "$record"; }
val() { awk -F: -v k="$1" '{ key = tolower($1); gsub(/[ \t]/, "", key) } key == k { v = $2; gsub(/[ \t\r,]/, "", v); print v; exit }' "$ans"; }
for k in definitely indirectly reachable; do
    [ -n "$(val $k)" ] || fail "lost.txt has no \"$k:\" line."
done
[ "$(val definitely)" = "$(rec definitely)" ] || fail "The \"definitely:\" number isn't right. It's the bytes of the \"definitely lost\" line in the LEAK SUMMARY of valgrind --leak-check=full."
[ "$(val indirectly)" = "$(rec indirectly)" ] || fail "\"definitely:\" is right, but \"indirectly:\" isn't. Look at the next line of the LEAK SUMMARY: blocks that are lost only because the block pointing at them is lost."
[ "$(val reachable)" = "$(rec reachable)" ] || fail "The lost blocks are right, but \"reachable:\" isn't the \"still reachable\" figure of the LEAK SUMMARY."
pass "Definitely lost: $(rec definitely) bytes, indirectly lost: $(rec indirectly), still reachable: $(rec reachable). Indirect blocks are lost only because a definitely lost block points at them."
