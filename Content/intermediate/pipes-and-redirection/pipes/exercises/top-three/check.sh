set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/pipes
out=$ws/top3.txt

[ -s "$ws/access.log" ] || fail "access.log is missing. Use Reset Lesson to bring it back."
[ -e "$out" ] || fail "There's no top3.txt in ~/lessons/pipes yet."
[ -s "$out" ] || fail "top3.txt is empty. Check each stage of your pipeline on screen before adding > top3.txt."

expected=$(awk '{ print $1 }' "$ws/access.log" | sort | uniq -c | sort -rn | awk 'NR <= 3 { print $2 }')
# Accept bare addresses or uniq -c style "count address" lines.
got=$(awk 'NF { print $NF }' "$out")
lines=$(awk 'NF' "$out" | wc -l)

[ "$got" = "$expected" ] && pass "Those are the three busiest addresses, busiest first. Five small tools, one pipeline."
[ "$lines" -gt 3 ] && fail "top3.txt has $lines lines. End the pipeline with head -n 3 to keep only the top three."
[ "$lines" -lt 3 ] && fail "top3.txt has only $lines line(s); it should have three."
if [ "$(printf '%s\n' "$got" | sort)" = "$(printf '%s\n' "$expected" | sort)" ]; then
    fail "Right addresses, wrong order. Sort the counts numerically and in reverse: sort -rn."
fi
fail "top3.txt doesn't list the three most frequent addresses. Remember that uniq only merges adjacent lines, so sort before uniq -c."
