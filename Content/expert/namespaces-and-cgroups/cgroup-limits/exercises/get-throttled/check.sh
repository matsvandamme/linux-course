set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/limits-throttled
answer=$LEARNER_HOME/lessons/cgroup-limits/nr-throttled.txt
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
base=$(cat "$rec")
now=$(awk '$1 == "nr_throttled" { print $2 }' /sys/fs/cgroup/cpu.stat)
[ -n "$now" ] || fail "I can't read the nr_throttled counter in cpu.stat."

if [ ! -f "$answer" ]; then
    if [ "$now" -gt "$base" ]; then
        fail "The counter has moved (nr_throttled is $now, was $base). Write that number into ~/lessons/cgroup-limits/nr-throttled.txt."
    fi
    fail "~/lessons/cgroup-limits/nr-throttled.txt doesn't exist yet. Keep a process busy for a few seconds."
fi
given=$(tr -d '[:space:]' < "$answer")
case $given in
    ''|*[!0-9]*) fail "nr-throttled.txt should hold just a number, but it says \"$(head -c 40 "$answer" | head -n 1)\"." ;;
esac
if [ "$now" -le "$base" ]; then
    fail "The nr_throttled counter is still $now, as before the exercise. Keep a process busy for a few seconds."
fi
if [ "$given" -le "$base" ]; then
    fail "$given is not more than before the exercise. Run it, then read the counter again."
fi
if [ "$given" -gt "$now" ]; then
    fail "$given is higher than the counter's value now ($now). Copy the number from the file."
fi
pass "nr_throttled is $now: in that many 100 ms periods the cgroup used up its quota and had to wait."
