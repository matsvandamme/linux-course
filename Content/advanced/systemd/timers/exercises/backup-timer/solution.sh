set -euo pipefail
sudo tee /etc/systemd/system/sd-backup.timer >/dev/null <<'UNIT'
[Unit]
Description=Back up the notes every night

[Timer]
OnCalendar=*-*-* 02:30
Persistent=true

[Install]
WantedBy=timers.target
UNIT
systemd-analyze verify /etc/systemd/system/sd-backup.timer
sudo systemctl daemon-reload
sudo systemctl enable --now sd-backup.timer
