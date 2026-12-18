set -euo pipefail
sudo tee /etc/systemd/system/sd-heartbeat.service >/dev/null <<'UNIT'
[Unit]
Description=Linux Course heartbeat

[Service]
Type=exec
User=learner
WorkingDirectory=/home/learner/lessons/writing-units
ExecStart=/home/learner/lessons/writing-units/heartbeat.sh
Restart=on-failure

[Install]
WantedBy=multi-user.target
UNIT
sudo systemd-analyze verify /etc/systemd/system/sd-heartbeat.service
sudo systemctl daemon-reload
sudo systemctl enable --now sd-heartbeat.service
