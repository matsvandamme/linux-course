set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace managing-services
systemctl unmask postfix.service >/dev/null 2>&1 || true
systemctl start postfix.service
