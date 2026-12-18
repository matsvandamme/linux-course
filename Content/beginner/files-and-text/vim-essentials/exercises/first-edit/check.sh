set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/vim-essentials
file=$ws/todo.txt

[ -f "$file" ] || fail "todo.txt is missing. Use Reset Lesson to get it back."
want='Things to do this weekend
- clean the bike
- call grandma
- water the plants'
have=$(cat "$file")
[ "$have" = "$want" ] && pass "Saved: four lines, the new one at the end. Normal mode, Insert mode, Esc, :wq: that's the core of vim."

[ -e "$ws/.todo.txt.swp" ] && [ "$(wc -l < "$file")" -eq 3 ] && fail "todo.txt is still open in vim and the change isn't saved yet. Press Esc, then type :wq and Return."
grep -q 'water the plants' "$file" || fail "todo.txt doesn't have the new line yet. Add - water the plants at the end, then save with :wq."
last=$(tail -n 1 "$file")
[ "$last" != '- water the plants' ] && fail "The new line is there, but it isn't the last line. It belongs below - call grandma."
fail "The new line is at the end, but the file doesn't match exactly. Check the spelling, the leading '- ', and that the first three lines are unchanged."
