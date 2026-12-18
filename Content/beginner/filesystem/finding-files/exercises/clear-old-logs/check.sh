set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
logs=$LEARNER_HOME/lessons/finding-files/logs
record=/var/lib/linuxcourse/finding-files-clear-old-logs

[ -f "$record" ] || fail "The logs aren't set up. Use Reset Lesson to build them."
[ -d "$logs" ] || fail "The logs folder itself is gone. Use Reset Lesson to bring it back, and delete only the old .log files."

# The record holds each file's original mtime. Files keep ageing after setup, so judge each
# by its age now: .log files over 31 days old must be gone, younger than 29 days must stay,
# and files right at the 30-day limit may go either way.
now=$(date +%s)
while read -r mtime rel; do
    age=$(( (now - mtime) / 86400 ))
    case "$rel" in
        *.log) ;;
        *) [ -e "$logs/$rel" ] || fail "$rel is gone, but it isn't a .log file. Add -name '*.log' to your search; Reset Lesson brings the files back."
           continue ;;
    esac
    if [ -e "$logs/$rel" ]; then
        [ "$age" -gt 31 ] && fail "$rel is $age days old and still there. find's -mtime +30 matches logs older than 30 days."
    else
        [ "$age" -lt 29 ] && fail "$rel was only $age days old, but it's gone. Delete only logs older than 30 days; Reset Lesson brings the files back."
    fi
done < "$record"
pass "Every log older than 30 days is gone, and everything recent or not a log is still there."
