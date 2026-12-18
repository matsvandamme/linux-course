set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/route-between.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
for ns in "$LEFT" "$ROUTER" "$RIGHT"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done
fwd=$(ip netns exec "$ROUTER" cat /proc/sys/net/ipv4/ip_forward 2>/dev/null)
ip -n "$LEFT" route get "$NETB.2" >/dev/null 2>&1 || fail "$LEFT has no route to $NETB.2: it only knows its own network. Tell it where to send packets for other networks."
ip -n "$RIGHT" route get "$NETA.2" >/dev/null 2>&1 || fail "$RIGHT has no route back to $NETA.2. A packet can arrive and the answer still has nowhere to go."
[ "$fwd" = 1 ] || fail "The routes are there, but $ROUTER has net.ipv4.ip_forward=$fwd, so it throws away packets that aren't for itself."
ip netns exec "$LEFT" ping -c1 -W3 "$NETB.2" >/dev/null 2>&1 || fail "A ping from $LEFT to $NETB.2 still gets no answer. Check the gateway addresses in the routes: they must be the router's addresses on each side."
ip netns exec "$RIGHT" ping -c1 -W3 "$NETA.2" >/dev/null 2>&1 || fail "$LEFT reaches $RIGHT, but the other direction fails."
pass "$LEFT and $RIGHT now talk through $ROUTER: routes on both ends, and forwarding switched on in the router."
