set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/pi-scheduling-policy

[ -f "$record" ] || fail "This exercise's starting state is missing. Use Reset Lesson to set it up again."
want=$(cat "$record")
pid=$(pgrep -o -u "$LEARNER" -x pi-nightjob)
[ -n "$pid" ] || fail "pi-nightjob isn't running any more. Use Reset Lesson to start it again."

have=$(chrt -p "$pid" | awk '/policy/ { print $NF }')
[ "$have" = "$want" ] && pass "pi-nightjob runs under $want, a policy an ordinary user may choose: no CAP_SYS_NICE needed to give CPU time away."
if [ "$have" = SCHED_IDLE ]; then
    fail "pi-nightjob is under SCHED_IDLE, not $want, and an ordinary user can't leave SCHED_IDLE (it needs nice values below the RLIMIT_NICE limit, which is 0). Use Reset Lesson and try again."
fi
case $have in
    SCHED_OTHER) fail "pi-nightjob still runs under the default policy, SCHED_OTHER. Read ~/lessons/scheduling/assignment.txt and change its policy with chrt -p." ;;
    *) fail "pi-nightjob runs under $have, but the assignment is $want. Set the right policy with chrt -p." ;;
esac
