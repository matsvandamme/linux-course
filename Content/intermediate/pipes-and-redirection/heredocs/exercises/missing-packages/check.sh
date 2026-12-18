set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/heredocs
out=$ws/missing.txt

[ -s "$ws/required.txt" ] && [ -s "$ws/installed.txt" ] || fail "required.txt or installed.txt is missing. Use Reset Lesson to bring them back."
expected=$(comm -23 <(sort "$ws/required.txt") <(sort "$ws/installed.txt"))

[ -e "$out" ] || fail "There's no missing.txt in ~/lessons/heredocs yet."
content=$(cat "$out")
[ "$content" = "$expected" ] && pass "Those are the packages still to install. comm read two pipes as if they were sorted files."
[ "$(sort "$out")" = "$expected" ] && fail "Right names, but missing.txt should be sorted."
inst=$(comm -12 <(sort "$ws/required.txt") <(sort "$ws/installed.txt"))
[ -n "$content" ] && [ "$content" = "$inst" ] && fail "missing.txt lists the packages that ARE installed. Which column of comm do you need?"
grep -x -e bash -e coreutils -e sed "$out" >/dev/null && fail "missing.txt includes packages that are only in installed.txt. Show only the lines unique to required.txt (comm -23)."
fail "missing.txt should list, sorted, the names in required.txt that aren't in installed.txt."
