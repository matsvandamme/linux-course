set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/limits-pids
answer=$LEARNER_HOME/lessons/cgroup-limits/pids-max-events.txt
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
base=$(cat "$rec")
now=$(awk '$1 == "max" { print $2 }' /sys/fs/cgroup/pids.events)
[ -n "$now" ] || fail "I can't read the max counter in pids.events."

if [ ! -f "$answer" ]; then
    if [ "$now" -gt "$base" ]; then
        fail "The counter has moved (max is $now, was $base). Write that number into ~/lessons/cgroup-limits/pids-max-events.txt."
    fi
    fail "~/lessons/cgroup-limits/pids-max-events.txt doesn't exist yet. Start more processes than pids.max allows."
fi
given=$(tr -d '[:space:]' < "$answer")
case $given in
    ''|*[!0-9]*) fail "pids-max-events.txt should hold just a number, but it says \"$(head -c 40 "$answer" | head -n 1)\"." ;;
esac
if [ "$now" -le "$base" ]; then
    fail "The max counter is still $now, as before the exercise. Start more processes than pids.max allows."
fi
if [ "$given" -le "$base" ]; then
    fail "$given is not more than before the exercise. Run it, then read the counter again."
fi
if [ "$given" -gt "$now" ]; then
    fail "$given is higher than the counter's value now ($now). Copy the number from the file."
fi
pass "pids.events says max $now: that many forks were refused with EAGAIN. Nothing was killed."
