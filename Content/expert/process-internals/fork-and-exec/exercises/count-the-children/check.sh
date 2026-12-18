set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/fork-and-exec/children.txt
record=/var/lib/linuxcourse/pi-fork-and-exec-spawner

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
want_children=$(awk -F= '$1 == "children" { print $2 }' "$record")
want_status=$(awk -F= '$1 == "status" { print $2 }' "$record")

[ -f "$answer" ] || fail "There's no ~/lessons/fork-and-exec/children.txt yet."

# Accept "children=4", "children = 4" and the like.
value() { awk -F= -v key="$1" '{ k = $1; gsub(/[ \t]/, "", k) } k == key { v = $2; gsub(/[ \t\r]/, "", v); print v; exit }' "$answer"; }
got_children=$(value children)
got_status=$(value status)

[ -n "$got_children" ] || fail "children.txt has no children= line."
[ -n "$got_status" ] || fail "children.txt has no status= line."

if [ "$got_children" != "$want_children" ]; then
    fail "pi-spawner doesn't create $got_children children. Count the clone() calls made by pi-spawner's own PID in strace -f's output."
fi
if [ "$got_status" != "$want_status" ]; then
    fail "The child count is right, but $got_status isn't the failing child's status. Look for the child whose exit_group() argument isn't 0."
fi
pass "Right: $want_children children, one of which exited with $want_status. strace -f followed every fork() and showed each child's exit."
