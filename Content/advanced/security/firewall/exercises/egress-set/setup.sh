set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace firewall
install -d -m 700 /var/lib/linuxcourse
if nft list table ip nat 2>/dev/null | grep 'DOCKER_OUTPUT' >/dev/null; then
    nft list table ip nat > /var/lib/linuxcourse/security-firewall-nat.nft
fi
