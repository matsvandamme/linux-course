set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/text-tools
out=$ws/ranked.txt

[ -f "$ws/scores.txt" ] || fail "scores.txt is missing. Use Reset Lesson to bring it back."
[ -f "$out" ] || fail "There's no ranked.txt in ~/lessons/text-tools yet."
have=$(cat "$out")
[ "$have" = "$(sort -t : -k 2,2nr "$ws/scores.txt")" ] && pass "ranked.txt runs from $(head -n 1 "$out" | cut -d : -f 1) at the top down to $(tail -n 1 "$out" | cut -d : -f 1). -t and -k pick the column, -n and -r the order."

[ -z "$have" ] && fail "ranked.txt is empty. Write sort's output into it with -o ranked.txt or > ranked.txt."
[ "$(sort "$out")" = "$(sort "$ws/scores.txt")" ] || fail "ranked.txt doesn't hold the same 15 lines as scores.txt. Sort scores.txt itself, without changing the lines."
[ "$have" = "$(sort -t : -k 2,2n "$ws/scores.txt")" ] && fail "The lowest score is at the top. Add -r to reverse the order."
[ "$have" = "$(sort -t : -k 2,2r "$ws/scores.txt")" ] && fail "That's alphabetical order of the scores, so 9 comes before 100. Add -n to compare them as numbers."
[ "$have" = "$(sort -t : -k 2,2 "$ws/scores.txt")" ] && fail "That's alphabetical order of the scores, lowest first. Add -n for numbers and -r for highest first."
[ "$have" = "$(sort "$ws/scores.txt")" ] || [ "$have" = "$(sort -r "$ws/scores.txt")" ] && fail "ranked.txt is sorted by name. Use -t : to split at the colon and -k 2 to sort on the score."
fail "ranked.txt has the right lines but not in the right order: highest score first, compared as numbers."
