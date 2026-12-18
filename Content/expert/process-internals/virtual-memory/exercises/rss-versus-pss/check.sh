set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/virtual-memory/memory.txt

pid=$(pgrep -o -u "$LEARNER" -x pi-sharer)
[ -n "$pid" ] || fail "pi-sharer isn't running any more. Use Reset Lesson to start it again."
pgrep -u "$LEARNER" -x pi-twin >/dev/null || fail "pi-twin, which shares memory with pi-sharer, isn't running any more. Use Reset Lesson to start both again."
[ -f "$answer" ] || fail "There's no ~/lessons/virtual-memory/memory.txt yet."

# smaps_rollup needs a ptrace-mode read check, which root fails here: read it as the learner.
rollup=$(runuser -u "$LEARNER" -- cat "/proc/$pid/smaps_rollup" 2>/dev/null)
live_rss=$(awk '/^Rss:/ { print $2 }' <<<"$rollup")
live_pss=$(awk '/^Pss:/ { print $2 }' <<<"$rollup")
[ -n "$live_rss" ] && [ -n "$live_pss" ] || fail "Couldn't read pi-sharer's smaps_rollup. Use Reset Lesson and try again."

value() { awk -F= -v key="$1" '{ k = $1; gsub(/[ \t]/, "", k) } k == key { v = $2; gsub(/[^0-9]/, "", v); print v; exit }' "$answer"; }
got_rss=$(value rss_kb)
got_pss=$(value pss_kb)
[ -n "$got_rss" ] || fail "memory.txt has no rss_kb= line with a number."
[ -n "$got_pss" ] || fail "memory.txt has no pss_kb= line with a number."

# Shared library pages are shared with other processes too, so allow 1 MiB or 2 %.
close() { awk -v a="$1" -v b="$2" 'BEGIN { d = a - b; if (d < 0) d = -d; t = b * 0.02; if (t < 1024) t = 1024; exit !(d <= t) }'; }
if [ "$got_rss" = "$live_pss" ] && [ "$got_pss" = "$live_rss" ]; then
    fail "You swapped the two values: RSS is the larger one, PSS the smaller."
fi
close "$got_rss" "$live_rss" || fail "pi-sharer's RSS (in kB) isn't $got_rss. Read the Rss: line of /proc/PID/smaps_rollup for the parent, pi-sharer, not pi-twin."
close "$got_pss" "$live_pss" || fail "The RSS is right, but pi-sharer's PSS isn't $got_pss kB. Read the Pss: line of the same smaps_rollup."
pass "Right: RSS $live_rss kB but PSS only $live_pss kB. The shared mapping is resident in both pi-sharer and pi-twin, so each is charged half of it."
