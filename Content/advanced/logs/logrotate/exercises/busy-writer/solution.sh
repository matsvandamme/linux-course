set -euo pipefail
cat > /home/learner/lessons/logrotate/worker.conf <<'CONF'
/home/learner/lessons/logrotate/worker/worker.log {
    rotate 2
    copytruncate
    missingok
    notifempty
}
CONF
logrotate -f -s /home/learner/lessons/logrotate/state /home/learner/lessons/logrotate/worker.conf
