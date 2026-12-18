set -euo pipefail
sudo tee /etc/systemd/system/sd-stack.target >/dev/null <<'UNIT'
[Unit]
Description=Linux Course demo stack
Wants=sd-db.service sd-app.service
UNIT
sudo systemctl daemon-reload
sudo systemctl start sd-stack.target
