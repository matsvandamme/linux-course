set -euo pipefail
echo /opt/pm-banner/lib | sudo tee /etc/ld.so.conf.d/pm-banner.conf >/dev/null
sudo ldconfig
