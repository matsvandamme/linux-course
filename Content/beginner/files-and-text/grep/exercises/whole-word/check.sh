set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/grep
dir=$ws/allergy

[ -d "$ws/recipes" ] || fail "The recipes folder is missing. Use Reset Lesson to bring it back."
want=$(grep -rlw nut "$ws/recipes" | head -n 1)
want=$(basename "$want")
[ -e "$dir/$want" ] && pass "$want is the one. Without -w, grep would also have matched nutmeg, coconut, doughnut, peanuts and nutrients."

other=$(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
if [ -n "$other" ]; then
    fail "$other isn't it: its 'nut' is only part of a longer word. Add -w so grep matches whole words only, then rm the wrong file."
fi
fail "The allergy folder is still empty."
