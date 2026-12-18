set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/memory-pressure/oom-evidence.txt
record=/var/lib/linuxcourse/pi-oom-baseline

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
baseline=$(cat "$record")
current=$(awk '/^oom_kill / { print $2 }' /sys/fs/cgroup/memory.events)

[ "$current" -gt "$baseline" ] || fail "memory.events still shows oom_kill $current, the same as when you started. Nothing has been killed for lack of memory yet: allocate and touch more than memory.max plus memory.swap.max allow."
[ -f "$answer" ] || fail "The kernel did kill something (oom_kill went from $baseline to $current). Now record the evidence in ~/lessons/memory-pressure/oom-evidence.txt."

value() { awk -F= -v key="$1" '{ k = $1; gsub(/[ \t]/, "", k) } k == key { v = $2; gsub(/[^0-9]/, "", v); print v; exit }' "$answer"; }
status=$(value exit_status)
before=$(value oom_kill_before)
after=$(value oom_kill_after)
[ -n "$status" ] && [ -n "$before" ] && [ -n "$after" ] || fail "oom-evidence.txt needs three lines: exit_status=, oom_kill_before= and oom_kill_after=, each with a number."

[ "$status" = 137 ] || fail "exit_status=$status isn't what a killed process reports. A process ended by SIGKILL (signal 9) gives 128 + 9."
[ "$before" -ge "$baseline" ] && [ "$before" -lt "$current" ] || fail "oom_kill_before=$before doesn't fit memory.events: it started this exercise at $baseline and is $current now. Read the oom_kill line right before you start the allocator."
if [ "$after" -le "$before" ] || [ "$after" -gt "$current" ]; then
    fail "oom_kill_after=$after doesn't fit memory.events (now $current, and it must be higher than $before). Read it again right after the kill."
fi
pass "Confirmed: exit status 137 and oom_kill went from $before to $after. No dmesg needed: the cgroup's own counters are the evidence."
