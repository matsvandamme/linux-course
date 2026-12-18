set -euo pipefail
cat > /home/learner/lessons/logrotate/app.conf <<'CONF'
/home/learner/lessons/logrotate/app/app.log {
    rotate 3
    compress
    delaycompress
    missingok
    notifempty
    create 0640
}
CONF
logrotate -d -s /home/learner/lessons/logrotate/state /home/learner/lessons/logrotate/app.conf 2>/dev/null
logrotate -f -s /home/learner/lessons/logrotate/state /home/learner/lessons/logrotate/app.conf
