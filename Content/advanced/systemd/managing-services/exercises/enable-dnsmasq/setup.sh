set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-services
systemctl unmask dnsmasq.service >/dev/null 2>&1 || true
systemctl disable --now dnsmasq.service >/dev/null 2>&1 || true
