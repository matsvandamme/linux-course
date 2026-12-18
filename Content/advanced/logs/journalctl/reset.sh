set -euo pipefail
# Remove the lesson's units and its record. Journal entries stay: the journal is append-only.
for unit in logs-backup logs-sensor-north logs-sensor-south logs-sensor-east; do
    systemctl stop "$unit.service" 2>/dev/null || true
    systemctl reset-failed "$unit.service" 2>/dev/null || true
done
rm -f /etc/systemd/system/logs-backup.service /var/lib/linuxcourse/logs-journal-culprit
systemctl daemon-reload
