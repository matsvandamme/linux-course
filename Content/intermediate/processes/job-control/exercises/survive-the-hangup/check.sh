set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

pids=$(pgrep -u "$LEARNER" -x keeper)
[ -n "$pids" ] || fail "keeper isn't running. Start ~/lessons/job-control/keeper so that it ignores hang-ups."
for pid in $pids; do
    mask=$(awk '/^SigIgn:/ { print $2 }' "/proc/$pid/status" 2>/dev/null)
    [ -n "$mask" ] || continue
    # SIGHUP is signal 1: the lowest bit of the SigIgn mask.
    if (( 16#$mask & 1 )); then
        pass "keeper (PID $pid) ignores SIGHUP (SigIgn: $mask), so it will keep running when the terminal goes away."
    fi
done
fail "keeper is running, but it doesn't ignore SIGHUP, so closing the terminal would end it. Stop it and start it again under nohup."
