set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/reading-files

[ -f "$ws/tickets.txt" ] || fail "tickets.txt is missing. Use Reset Lesson to bring it back."
want=$(awk 'NR == 3 { print $1 }' "$ws/tickets.txt")
[ -e "$ws/$want" ] && pass "$want is the third ticket in the queue. head -n 3 showed you exactly the lines you needed."

# A TCK-* file that isn't the third one: say which line it came from.
other=$(find "$ws" -maxdepth 1 -name 'TCK-*' -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    line=$(awk -v id="$other" '$1 == id { print NR; exit }' "$ws/tickets.txt")
    if [ -n "$line" ]; then
        fail "$other is on line $line of tickets.txt, not line 3. Remove it with rm and look at head -n 3 again."
    fi
    fail "$other isn't in tickets.txt at all. Check the spelling, including the TCK- prefix."
fi
fail "There's no file named after the third ticket in ~/lessons/reading-files yet."
