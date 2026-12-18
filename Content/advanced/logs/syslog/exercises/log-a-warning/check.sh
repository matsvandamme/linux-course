set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
audit=/var/log/logs-course-priorities.log

pgrep -x rsyslogd >/dev/null || fail "rsyslogd isn't running, so nothing is being logged. Start it with sudo rsyslogd, or use Reset Lesson."
[ -f "$audit" ] || fail "The course's record of priorities is missing. Use Reset Lesson to set it up again."

# Lines look like: "local0.warning backup: Disk almost full on /backup" (or "backup[1234]:" with -i).
right=$(awk 'tolower($0) ~ /disk almost full/ && $1 == "local0.warning" && $2 ~ /^backup(\[[0-9]+\])?:$/ { n++ } END { print n + 0 }' "$audit")
[ "$right" -gt 0 ] && pass "rsyslogd received your message as local0.warning, tagged backup. In /var/log/syslog it looks like any other line: the priority isn't written there."

seen=$(awk 'tolower($0) ~ /disk almost full/ { line = $1 " " $2 } END { print line }' "$audit")
if [ -n "$seen" ]; then
    prio=${seen%% *}
    tag=${seen#* }
    tag=${tag%:}
    [ "$prio" != local0.warning ] && fail "Your message arrived as $prio. Choose the facility and severity with -p facility.severity."
    fail "Your message arrived as local0.warning but tagged \"$tag\". Set the tag with -t backup."
fi
fail "No message containing \"Disk almost full\" has reached rsyslogd yet."
