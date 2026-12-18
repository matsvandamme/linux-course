set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/io
before=$ws/diskstats-before.txt
after=$ws/diskstats-after.txt
answer=$ws/disk-answer.txt

[ -f "$before" ] && [ -f "$after" ] || fail "The two snapshots are missing. Use Reset Lesson to create them."
[ -f "$answer" ] || fail "Write your answer to ~/lessons/io/disk-answer.txt, for example: w_s=100 wkb_s=800 w_await=3 util=40."

# What iostat -x would report for device vdz over the 10 seconds between the snapshots.
expected=$(awk '
    $3 == "vdz" { n++; for (i = 1; i <= 11; i++) v[n, i] = $(i + 3) }
    END {
        dw = v[2, 5] - v[1, 5]
        printf "w_s=%.2f wkb_s=%.2f w_await=%.2f util=%.2f\n", dw / 10, (v[2, 7] - v[1, 7]) / 20, (v[2, 8] - v[1, 8]) / dw, (v[2, 10] - v[1, 10]) / 100
    }' "$before" "$after")

wrong=()
for key in w_s wkb_s w_await util; do
    want=$(printf '%s\n' "$expected" | tr ' ' '\n' | awk -F= -v k="$key" '$1 == k { print $2 }')
    got=$(awk -v k="$key" 'match(tolower($0), k "[ \t]*[:=][ \t]*[0-9]+([.][0-9]+)?") { s = substr($0, RSTART, RLENGTH); sub(/^[^0-9]*/, "", s); print s; exit }' "$answer")
    [ -n "$got" ] || fail "disk-answer.txt has no number for \"$key\". Write it as $key=NN."
    ok=$(awk -v g="$got" -v w="$want" 'BEGIN { d = g - w; if (d < 0) d = -d; print (d <= 0.5) ? "yes" : "no" }')
    [ "$ok" = yes ] || wrong+=("$key")
done
if [ ${#wrong[@]} -gt 0 ]; then
    fail "Not right yet for: ${wrong[*]}. Use only the vdz line, subtract the two snapshots, and divide by the 10 seconds between them. A sector is 512 bytes."
fi
pass "Correct. That's all iostat does: it subtracts two readings of /proc/diskstats and divides by the interval."
