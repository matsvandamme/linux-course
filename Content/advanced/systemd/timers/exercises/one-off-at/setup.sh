set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace timers
script=$LEARNER_HOME/lessons/timers/report.sh
cat > "$script" <<'SCRIPT'
#!/bin/bash
# Appends a one-line system report to ~/lessons/timers/report.log.
echo "$(date '+%F %T') load: $(cut -d' ' -f1-3 /proc/loadavg)" >> /home/learner/lessons/timers/report.log
SCRIPT
chown learner:learner "$script"
chmod 755 "$script"
systemctl is-active --quiet atd || systemctl start atd
