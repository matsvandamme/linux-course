set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/reading-files

[ -f "$ws/handbook.txt" ] || fail "handbook.txt is missing. Use Reset Lesson to bring it back."
server=$(awk '/door code for the server room/ { gsub(/[^0-9]/, "", $0); print; exit }' "$ws/handbook.txt")
bike=$(awk '/door code for the bike shed/ { gsub(/[^0-9]/, "", $0); print; exit }' "$ws/handbook.txt")

[ -e "$ws/code-$server" ] && pass "code-$server is right. Searching with / beats scrolling through 1200 lines."
[ -e "$ws/code-$bike" ] && fail "code-$bike opens the bike shed. Press n in less to jump to the next match, then rm the wrong file."
other=$(find "$ws" -maxdepth 1 -name 'code-*' -printf '%f\n' 2>/dev/null | head -n 1)
[ -n "$other" ] && fail "$other isn't the server room's code. Search again in less with /door code."
fail "There's no code-NNNN file in ~/lessons/reading-files yet."
