set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/method
before=$ws/stat-before.txt
after=$ws/stat-after.txt
answer=$ws/answer.txt

[ -f "$before" ] && [ -f "$after" ] || fail "The two snapshots are missing. Use Reset Lesson to create them."
[ -f "$answer" ] || fail "Write your answer to ~/lessons/method/answer.txt, for example: busy=40 iowait=10 steal=5 (percentages of the interval)."

# Expected percentages, from the aggregate "cpu" line of both snapshots.
expected=$(awk '
    FNR == 1 { file++ }
    $1 == "cpu" { for (i = 1; i <= 8; i++) v[file, i] = $(i + 1) }
    END {
        for (i = 1; i <= 8; i++) { d[i] = v[2, i] - v[1, i]; total += d[i] }
        printf "busy=%.2f iowait=%.2f steal=%.2f\n", 100 * (total - d[4] - d[5]) / total, 100 * d[5] / total, 100 * d[8] / total
    }' "$before" "$after")

wrong=()
for key in busy iowait steal; do
    want=$(printf '%s\n' "$expected" | tr ' ' '\n' | awk -F= -v k="$key" '$1 == k { print $2 }')
    got=$(awk -v k="$key" 'match(tolower($0), k "[ \t]*[:=][ \t]*[0-9]+([.][0-9]+)?") {
            s = substr($0, RSTART, RLENGTH); sub(/^[^0-9]*/, "", s); print s; exit }' "$answer")
    if [ -z "$got" ]; then
        fail "answer.txt has no number for \"$key\". Write it as $key=NN."
    fi
    ok=$(awk -v g="$got" -v w="$want" 'BEGIN { d = g - w; if (d < 0) d = -d; print (d <= 0.5) ? "yes" : "no" }')
    [ "$ok" = yes ] || wrong+=("$key")
done

if [ ${#wrong[@]} -gt 0 ]; then
    fail "Not right yet for: ${wrong[*]}. Subtract the two snapshots field by field, use only the line labelled \"cpu\", and remember guest is already part of user."
fi
pass "Correct. iowait and steal are just two columns of the same ledger; top, vmstat and mpstat all start from these counters."
