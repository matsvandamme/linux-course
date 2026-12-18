set -euo pipefail
file=/etc/systemd/system/sd-clock.service
sudo sed -i -e 's/^Type=simpel$/Type=simple/' -e 's#/usr/bin/slep#/usr/bin/sleep#' -e 's/^Restart=sometimes$/Restart=on-failure/' "$file"
systemd-analyze verify "$file"
sudo systemctl daemon-reload
sudo systemctl start sd-clock
