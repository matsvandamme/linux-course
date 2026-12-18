set -euo pipefail
# Stop the rsyslogd the setups started and remove the lesson's drop-ins and log files.
pkill -x rsyslogd || true
for _ in $(seq 50); do pgrep -x rsyslogd >/dev/null || break; sleep 0.1; done
rm -f /run/rsyslogd.pid \
    /etc/rsyslog.d/10-logs-course.conf /etc/rsyslog.d/60-logs-local5.conf \
    /var/log/logs-course-priorities.log /var/log/logs-local5.log
