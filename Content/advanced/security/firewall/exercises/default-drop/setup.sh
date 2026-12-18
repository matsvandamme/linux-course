set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace firewall
# Keep a copy of Docker's DNS rules (table ip nat), so Reset Lesson can repair a flushed ruleset.
install -d -m 700 /var/lib/linuxcourse
if nft list table ip nat 2>/dev/null | grep 'DOCKER_OUTPUT' >/dev/null; then
    nft list table ip nat > /var/lib/linuxcourse/security-firewall-nat.nft
fi
# An SSH server that should stay reachable...
install -d -m 755 /run/sshd
[ -n "$(ss -Htln 'sport = :22')" ] || /usr/sbin/sshd
# ...and an internal "admin panel" on port 8080 that the network must not reach.
if [ -z "$(ss -Htln 'sport = :8080')" ]; then
    setsid socat TCP-LISTEN:8080,reuseaddr,fork SYSTEM:'echo admin panel: internal use only' </dev/null >/dev/null 2>&1 &
    sleep 0.3
fi
