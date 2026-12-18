set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace routing-and-nat
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/dns-in-namespace.env
if [ ! -s "$env" ]; then
    words=(cedar birch alder maple willow rowan)
    printf 'NS=an-dn-%s-%d\nNET=10.%d.%d\n' "${words[$(( RANDOM % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 90 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" > "$env"
fi
. "$env"
[ -e "/run/netns/$NS" ] || ip netns add "$NS"
if ! ip -n "$NS" link show an-dnn >/dev/null 2>&1; then
    ip link add an-dnr type veth peer name an-dnn netns "$NS"
    ip addr add "$NET.1/24" dev an-dnr
    ip link set an-dnr up
    ip -n "$NS" addr add "$NET.2/24" dev an-dnn
    ip -n "$NS" link set an-dnn up
    ip -n "$NS" link set lo up
    ip -n "$NS" route add default via "$NET.1"
fi
if ! nft list table ip an-dnnat >/dev/null 2>&1; then
    nft add table ip an-dnnat
    nft add chain ip an-dnnat postrouting '{ type nat hook postrouting priority srcnat; policy accept; }'
    nft add rule ip an-dnnat postrouting ip saddr "$NET.0/24" oifname "eth0" masquerade
fi
if [ "$(cat /proc/sys/net/ipv4/ip_forward)" != 1 ]; then
    unshare --mount sh -c 'mount -o remount,rw /proc/sys && sysctl -qw net.ipv4.ip_forward=1'
fi
rm -rf "/etc/netns/$NS"
cat > "$WORKSPACE/dns-in-namespace.txt" <<PLAN
The namespace $NS already reaches the peer by address, through NAT.
But names don't resolve inside it: the container's resolver, 127.0.0.11, doesn't exist there.

Make this command work: sudo ip netns exec $NS curl http://www.course.test/status
The peer runs a DNS server for the zone course.test.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/dns-in-namespace.txt"
