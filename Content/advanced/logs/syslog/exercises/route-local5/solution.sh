set -euo pipefail
printf 'local5.warning\t/var/log/logs-local5.log\n' | sudo tee /etc/rsyslog.d/60-logs-local5.conf >/dev/null
sudo rsyslogd -N1 2>/dev/null
# rsyslogd reads its configuration only at start-up: stop it, wait until it's gone, start it again.
sudo pkill -x rsyslogd
while pgrep -x rsyslogd >/dev/null; do sleep 0.1; done
sudo rsyslogd 2>/dev/null
