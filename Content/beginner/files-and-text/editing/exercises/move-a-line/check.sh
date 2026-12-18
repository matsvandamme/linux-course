set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/editing/make-tea.txt

[ -f "$file" ] || fail "make-tea.txt is missing. Use Reset Lesson to get it back."
want='How to make tea
1. Boil the water.
2. Put a tea bag in the cup.
3. Pour the water into the cup.
4. Wait three minutes.
5. Remove the tea bag.'
have=$(cat "$file")
[ "$have" = "$want" ] && pass "Steps 1 to 5 are in order. Control-K and Control-U are nano's cut and paste."

count=$(grep -c 'Wait three minutes' "$file")
[ "$count" -eq 0 ] && fail "Step 4 has disappeared: it's cut but not pasted. Put the cursor at the start of step 5's line and press Control-U, or press Alt-U to undo."
[ "$count" -gt 1 ] && fail "Step 4 is in the file $count times. Remove the extra copy with Control-K."
first=$(sed -n 3p "$file")
[ "$first" = "4. Wait three minutes." ] && fail "Step 4 is still on line 3. Cut it with Control-K, move to step 5's line, then paste with Control-U, and save."
fail "The steps aren't in the order 1, 2, 3, 4, 5 yet, or a line was changed. Check every line against the exercise."
