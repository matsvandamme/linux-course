set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/core-dumps-and-valgrind/victim
record=/var/lib/linuxcourse/bd-core-report

[ -f "$record" ] && [ -x "$dir/report" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
want_fn=$(awk -F= '$1 == "function" { print $2 }' "$record")
want_line=$(awk -F= '$1 == "line" { print $2 }' "$record")

# 1. A genuine core file of ./report must exist (any name; ulimit -c and gdb's generate-core-file both work).
found=""
shopt -s nullglob
for f in "$dir"/*; do
    [ -f "$f" ] || continue
    file -b "$f" 2>/dev/null | grep -q 'core file' || continue
    top=$(cd "$dir" && runuser -u learner -- env DEBUGINFOD_URLS= gdb -q -batch -ex 'bt 1' ./report "$f" 2>&1 | grep -m1 '^#0 ')
    printf '%s\n' "$top" | grep -Eq " $want_fn \\(" && { found=$f; break; }
done
[ -n "$found" ] || fail "There's no core file of ./report in ~/lessons/core-dumps-and-valgrind/victim that shows the crash. Enable core dumps in your shell (ulimit -c), run ./report, and look for a file named core."

# 2. The diagnosis read from it.
ans=$dir/postmortem.txt
[ -f "$ans" ] || fail "The core file is there. Open it with gdb, then write the function and line of the crash to postmortem.txt."
val() { awk -F: -v k="$1" '{ key = tolower($1); gsub(/[ \t]/, "", key) } key == k { v = $2; gsub(/[ \t\r]/, "", v); print v; exit }' "$ans"; }
[ "$(val function)" = "$want_fn" ] || fail "The \"function:\" line of postmortem.txt isn't the function that crashed. In gdb, bt shows it as frame #0."
[ "$(val line)" = "$want_line" ] || fail "The function is right, but the \"line:\" number isn't. gdb prints it after the function name, as report.c:NUMBER."
pass "A real core file, read after the fact: report died in $want_fn at line $want_line, and you never had to rerun it."
