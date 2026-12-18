set -euo pipefail
sudo mkdir -p /etc/systemd/system/sd-app.service.d
printf '[Unit]\nRequires=sd-db.service\nAfter=sd-db.service\n' | sudo tee /etc/systemd/system/sd-app.service.d/database.conf >/dev/null
sudo systemctl daemon-reload
sudo systemctl start sd-app
