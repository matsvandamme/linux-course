set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/cpu-and-memory/throttled.txt
baseline_file=/var/lib/linuxcourse/pf-cpumem-throttle-baseline

[ -f "$baseline_file" ] || fail "The exercise isn't set up. Use Reset Lesson."
[ -f "$answer" ] || fail "Run the stress-ng command, then write the nr_throttled value from /sys/fs/cgroup/cpu.stat to ~/lessons/cpu-and-memory/throttled.txt."

baseline=$(cat "$baseline_file")
now=$(awk '$1 == "nr_throttled" { print $2 }' /sys/fs/cgroup/cpu.stat)
given=$(grep -oE '[0-9]+' "$answer" | head -n 1 || true)
[ -n "$given" ] || fail "throttled.txt doesn't contain a number. Write just the nr_throttled value."

if [ "$now" -lt $(( baseline + 5 )) ]; then
    fail "This container hasn't been throttled yet. Run the stress-ng command from the exercise and wait for it to finish."
fi
if [ "$given" -lt $(( baseline + 5 )) ]; then
    fail "That number is from before the stress test (or from a different file). Read nr_throttled from /sys/fs/cgroup/cpu.stat after stress-ng has finished."
fi
if [ "$given" -gt "$now" ]; then
    fail "That's more than cpu.stat reports now. Copy nr_throttled exactly as the kernel shows it."
fi
pass "Recorded: the container was throttled $given times in total, and the stress test added at least $(( given - baseline )). The CPU was free; the quota wasn't."
