set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/dpkg-queries/answer
record=/var/lib/linuxcourse/dpkg-queries-file

[ -f "$record" ] || fail "The question isn't set up. Use Reset Lesson to create it."
file=$(cat "$record")
owner=$(dpkg-query -S "$file" 2>/dev/null | awk -F': ' 'NR == 1 { print $1 }')
[ -n "$owner" ] || fail "dpkg doesn't know who owns $file any more. Use Reset Lesson to get a new question."

[ -e "$dir/$owner" ] && pass "Right: $file belongs to the package $owner. Program and package names often differ."
program=$(basename "$file")
[ -e "$dir/$program" ] && fail "\"$program\" is the program's name. The package that installed it has a different name: ask dpkg."
other=$(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | awk 'NR == 1')
[ -n "$other" ] && fail "\"$other\" isn't the package that owns $file. Remove it with rm and search again."
fail "The answer folder is still empty."
