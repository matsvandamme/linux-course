set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace syslog

# A course drop-in that records every message with its facility.severity in front, so the
# learner (and the checks) can see what logger really sent. The default file formats don't show it.
dropin=/etc/rsyslog.d/10-logs-course.conf
want='# Logs course, lesson "Log files and syslog": record every message (except auth/authpriv) with its facility.severity.
template(name="LogsCoursePriority" type="string" string="%syslogfacility-text%.%syslogseverity-text% %syslogtag%%msg%\n")
*.*;auth,authpriv.none action(type="omfile" file="/var/log/logs-course-priorities.log" template="LogsCoursePriority" fileCreateMode="0644")'
changed=0
if [ "$(cat "$dropin" 2>/dev/null || true)" != "$want" ]; then
    printf '%s\n' "$want" > "$dropin"
    changed=1
fi

# There's no systemd in this lab, so run rsyslogd directly (it daemonizes itself).
# rsyslogd only reads its configuration at start-up: restart it if the drop-in is new.
if pgrep -x rsyslogd >/dev/null; then
    [ "$changed" -eq 0 ] && exit 0
    pkill -x rsyslogd || true
    for _ in $(seq 50); do pgrep -x rsyslogd >/dev/null || break; sleep 0.1; done
fi
rm -f /run/rsyslogd.pid
# imklog can't read /proc/kmsg without CAP_SYSLOG; that complaint is expected here.
rsyslogd 2>/dev/null
for _ in $(seq 50); do [ -S /dev/log ] && break; sleep 0.1; done
