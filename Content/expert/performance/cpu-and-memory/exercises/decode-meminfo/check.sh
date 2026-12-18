set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/cpu-and-memory
info=$ws/meminfo.txt
answer=$ws/meminfo-answer.txt

[ -f "$info" ] || fail "The snapshot is missing. Use Reset Lesson to create it."
[ -f "$answer" ] || fail "Write your answer to ~/lessons/cpu-and-memory/meminfo-answer.txt, for example: used=123 buffcache=456 swapused=0 (all in kB)."

# What `free -k` would print for these numbers.
read -r want_used want_cache want_swap < <(awk '
    /^MemTotal:/ { t = $2 } /^MemAvailable:/ { a = $2 } /^Buffers:/ { b = $2 } /^Cached:/ { c = $2 }
    /^SReclaimable:/ { s = $2 } /^SwapTotal:/ { st = $2 } /^SwapFree:/ { sf = $2 }
    END { print t - a, b + c + s, st - sf }' "$info")

wrong=()
for pair in "used:$want_used" "buffcache:$want_cache" "swapused:$want_swap"; do
    key=${pair%%:*}; want=${pair#*:}
    got=$(awk -v k="$key" 'match(tolower($0), k "[ \t]*[:=][ \t]*[0-9]+") { s = substr($0, RSTART, RLENGTH); sub(/^[^0-9]*/, "", s); print s; exit }' "$answer")
    [ -n "$got" ] || fail "meminfo-answer.txt has no number for \"$key\". Write it as $key=NNN."
    [ "$got" = "$want" ] || wrong+=("$key")
done
if [ ${#wrong[@]} -gt 0 ]; then
    fail "Not right yet for: ${wrong[*]}. Check free(1): used is total minus available, and buff/cache is Buffers + Cached + SReclaimable. Swap used is SwapTotal minus SwapFree."
fi
pass "Exactly what free -k would print. Note that Shmem, Dirty and SwapCached didn't enter into it, and that \"free\" memory isn't in any of these sums."
