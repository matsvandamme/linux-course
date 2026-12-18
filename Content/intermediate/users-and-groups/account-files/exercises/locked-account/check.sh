set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/account-files/locked
record=/var/lib/linuxcourse/account-files-locked

[ -f "$record" ] || fail "The puzzle isn't set up. Use Reset Lesson to create it."
target=$(cat "$record")

[ -e "$dir/$target" ] && pass "Right: $target's hash starts with !, so no password can ever match it."
other=$(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "\"$other\" has a normal hash. Look at the very first character of field 2 in each shadow line, then remove the wrong file."
fail "The locked folder is still empty. Read the shadow entries for erin, frank and gina with sudo."
