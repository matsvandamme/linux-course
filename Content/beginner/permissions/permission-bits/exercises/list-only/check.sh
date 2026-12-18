set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/permission-bits
record=/var/lib/linuxcourse/permission-bits-catalogue

[ -f "$record" ] && [ -d "$ws/catalogue" ] || fail "The catalogue folder is missing. Use Reset Lesson to put it back."
name=$(cat "$record")
[ -e "$ws/found/$name" ] && pass "Found it. r on catalogue let you read the list of names, but without x you can't open $name itself."
other=$(find "$ws/found" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "\"$other\" isn't the name in catalogue. Copy the name exactly as ls prints it, then remove $other."
fail "found/ is still empty. Try ls ~/lessons/permission-bits/catalogue."
