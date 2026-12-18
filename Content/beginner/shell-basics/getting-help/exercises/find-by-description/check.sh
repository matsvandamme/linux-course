set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
dir=$LEARNER_HOME/lessons/getting-help/answer

[ -e "$dir/ps" ] && pass "ps reports a snapshot of the current processes. You'll meet it properly in the Processes module."
other=$(find "$dir" -mindepth 1 -maxdepth 1 -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "\"$other\" isn't it. Search with man -k and read each description carefully."
fail "The answer folder is still empty."
