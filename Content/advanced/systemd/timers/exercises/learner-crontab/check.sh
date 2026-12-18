set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh

if ! entries=$(crontab -l -u learner 2>/dev/null); then
    grep -ls 'lessons/timers/report.sh' /etc/crontab /etc/cron.d/* >/dev/null 2>&1 \
        && fail "You put the job in a system crontab. This one belongs in learner's own crontab: run crontab -e as learner, without sudo."
    fail "learner has no crontab yet. Run crontab -e (without sudo)."
fi
line=$(printf '%s\n' "$entries" | grep -Ev '^[[:space:]]*#' | grep 'lessons/timers/report.sh' | head -n 1)
[ -n "$line" ] || fail "learner's crontab has no line that runs ~/lessons/timers/report.sh yet."
case $line in
    @*) fail "\"${line%% *}\" can't express weekdays at 07:15. Use the five time fields instead." ;;
esac
read -r minute hour dom month dow _ <<< "$line"
num() { [[ $1 =~ ^[0-9]+$ ]] && echo $((10#$1)) || echo "$1"; }
minute=$(num "$minute"); hour=$(num "$hour")
dow=$(printf '%s' "$dow" | tr '[:upper:]' '[:lower:]')
[ "$minute" = 15 ] && [ "$hour" = 7 ] || fail "The job runs at minute $minute of hour $hour. The first field is the minute and the second the hour: 07:15 is 15 7."
[ "$dom" = '*' ] && [ "$month" = '*' ] || fail "Day of month and month should both be *, so that only the weekday restricts the days."
case $dow in
    1-5|mon-fri|1,2,3,4,5|mon,tue,wed,thu,fri)
        pass "Weekdays at 07:15: cron checks the table every minute and will run report.sh as learner." ;;
    '*') fail "With * in the last field the job runs every day. Restrict it to Monday to Friday." ;;
esac
fail "The day-of-week field is \"$dow\". Monday to Friday is 1-5 (0 and 7 are Sunday)."
