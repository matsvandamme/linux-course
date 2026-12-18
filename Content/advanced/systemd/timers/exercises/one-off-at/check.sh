set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

tomorrow=$(date -d tomorrow +%F)
found=""
wrong=""
while read -r job wd mon day time year queue owner; do
    [ -n "${job:-}" ] || continue
    at -c "$job" 2>/dev/null | grep 'lessons/timers/report.sh' >/dev/null || continue
    if [ "$owner" != learner ]; then
        wrong="job $job belongs to $owner. Run at as yourself, without sudo, so the report runs as learner."
        continue
    fi
    when=$(date -d "$wd $mon $day $time $year" '+%F %H:%M' 2>/dev/null)
    if [ "$when" = "$tomorrow 09:00" ]; then found=$job; break; fi
    wrong="job $job runs at $when, not tomorrow at 09:00. Remove it with atrm $job and try again."
done < <(atq)

[ -n "$found" ] && pass "Job $found will run report.sh once, tomorrow at 09:00, and then it's gone. atq lists it, at -c $found shows the full script."
[ -n "$wrong" ] && fail "Almost: $wrong"
fail "There's no at job that runs ~/lessons/timers/report.sh yet. atq lists your jobs."
