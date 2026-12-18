set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/cpu-and-memory/chatty.txt
record=/var/lib/linuxcourse/pf-cpumem-roles

[ -f "$record" ] || fail "The tickers aren't set up. Use Reset Lesson to start them."
[ -f "$answer" ] || fail "Write the PID of the busiest ticker to ~/lessons/cpu-and-memory/chatty.txt."
want=$(awk '$1 == "fast" { print $2 }' "$record")
got=$(grep -oE '[0-9]+' "$answer" | head -n 1 || true)
[ -n "$got" ] || fail "chatty.txt doesn't contain a PID."

if [ "$got" = "$want" ]; then
    pkill -KILL -u "$LEARNER" -f "$LEARNER_HOME/lessons/cpu-and-memory/bin/" 2>/dev/null
    pass "That's the one: it sleeps and wakes up hundreds of times a second, so it makes the most voluntary context switches. The tickers have been stopped."
fi
case $got in
    "$(awk '$1 == "medium" { print $2 }' "$record")"|"$(awk '$1 == "slow" { print $2 }' "$record")")
        fail "$got is a ticker, but not the one with the most voluntary context switches. Compare cswch/s (pidstat -w) or voluntary_ctxt_switches in /proc/PID/status over a few seconds." ;;
esac
fail "$got isn't one of the pf-ticker processes. List them with pgrep -a pf-ticker."
