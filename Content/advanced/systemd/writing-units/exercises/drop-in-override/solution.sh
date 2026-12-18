set -euo pipefail
sudo mkdir -p /etc/systemd/system/sd-greeter.service.d
printf '[Service]\nEnvironment=GREETING=Goedemorgen\n' | sudo tee /etc/systemd/system/sd-greeter.service.d/override.conf >/dev/null
sudo systemctl daemon-reload
sudo systemctl restart sd-greeter
