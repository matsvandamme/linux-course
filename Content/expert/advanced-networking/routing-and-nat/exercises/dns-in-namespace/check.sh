set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/dns-in-namespace.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
[ -e "/run/netns/$NS" ] || fail "The namespace $NS is gone. Use Reset Lesson to recreate it."
nft list table ip nat >/dev/null 2>&1 || fail "Docker's table ip nat is gone, probably through nft flush ruleset. Use Reset Lesson."
peer=$(getent hosts peer | awk '{print $1; exit}')
file=/etc/netns/$NS/resolv.conf
[ -f "$file" ] || fail "There's no $file yet. ip netns exec bind-mounts that file over /etc/resolv.conf inside the namespace."
grep -E '^nameserver[[:space:]]+127\.' "$file" >/dev/null && fail "$file points at a loopback address, which is the namespace's own, empty, loopback."
grep -E '^nameserver[[:space:]]+[0-9]' "$file" >/dev/null || fail "$file has no nameserver line."
got=$(ip netns exec "$NS" curl -s -m 10 http://www.course.test/status 2>/dev/null)
case $got in
    *"peer is up"*) pass "$NS resolves www.course.test through the peer's DNS server: its own /etc/resolv.conf, laid over the container's by ip netns exec." ;;
esac
fail "$file exists, but curl http://www.course.test/status inside $NS still fails. Is the nameserver's address one that answers DNS for course.test? ($peer is the peer.)"
