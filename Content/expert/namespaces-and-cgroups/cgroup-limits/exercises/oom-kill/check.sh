set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/limits-oom
answer=$LEARNER_HOME/lessons/cgroup-limits/oom-kill.txt
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
base=$(cat "$rec")
now=$(awk '$1 == "oom_kill" { print $2 }' /sys/fs/cgroup/memory.events)
[ -n "$now" ] || fail "I can't read the oom_kill counter in memory.events."

if [ ! -f "$answer" ]; then
    if [ "$now" -gt "$base" ]; then
        fail "The counter has moved (oom_kill is $now, was $base). Write that number into ~/lessons/cgroup-limits/oom-kill.txt."
    fi
    fail "~/lessons/cgroup-limits/oom-kill.txt doesn't exist yet. Use more memory than memory.max allows."
fi
given=$(tr -d '[:space:]' < "$answer")
case $given in
    ''|*[!0-9]*) fail "oom-kill.txt should hold just a number, but it says \"$(head -c 40 "$answer" | head -n 1)\"." ;;
esac
if [ "$now" -le "$base" ]; then
    fail "The oom_kill counter is still $now, as before the exercise. Use more memory than memory.max allows."
fi
if [ "$given" -le "$base" ]; then
    fail "$given is not more than before the exercise. Run it, then read the counter again."
fi
if [ "$given" -gt "$now" ]; then
    fail "$given is higher than the counter's value now ($now). Copy the number from the file."
fi
pass "oom_kill is $now: the kernel killed your process the moment the cgroup couldn't stay under memory.max."
