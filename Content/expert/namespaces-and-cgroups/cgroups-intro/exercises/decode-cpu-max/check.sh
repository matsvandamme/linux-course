set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

rec=/var/lib/linuxcourse/namespaces-and-cgroups/cgroups-intro-cpu-max
answer=$LEARNER_HOME/lessons/cgroups-intro/percent.txt
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
[ -f "$answer" ] || fail "~/lessons/cgroups-intro/percent.txt doesn't exist yet."

read -r quota period < "$rec"
given=$(tr -d '[:space:]%' < "$answer")
case $given in
    ''|*[!0-9.]*|*.*.*) fail "percent.txt should hold a number such as 25 or 62.5, but it says \"$(head -c 40 "$answer" | head -n 1)\"." ;;
esac
want=$(awk -v q="$quota" -v p="$period" 'BEGIN { printf "%g", q / p * 100 }')
if awk -v got="$given" -v q="$quota" -v p="$period" 'BEGIN { d = got - q / p * 100; exit !(d > -0.01 && d < 0.01) }'; then
    pass "Yes: $quota of every $period microseconds is $want% of one CPU."
fi
if awk -v got="$given" -v q="$quota" -v p="$period" 'BEGIN { d = got - q / p; exit !(d > -0.001 && d < 0.001) }'; then
    fail "$given is the share as a fraction of one CPU. The prompt asks for a percentage: multiply by 100."
fi
fail "$given isn't right. The share of one CPU is quota divided by period, times 100."
