set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace routing-and-nat
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/route-between.env
if [ ! -s "$env" ]; then
    words=(red blue green amber teal plum)
    i=$(( RANDOM % 6 ))
    b=$(( 1 + RANDOM % 120 ))
    printf 'LEFT=an-rt-%s-%d\nROUTER=an-rt-%s-%d\nRIGHT=an-rt-%s-%d\nNETA=10.%d.%d\nNETB=10.%d.%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 2) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "${words[$(( (i + 4) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 70 + RANDOM % 10 ))" "$b" "$(( 70 + RANDOM % 10 ))" "$(( 130 + RANDOM % 120 ))" > "$env"
fi
. "$env"
for ns in "$LEFT" "$ROUTER" "$RIGHT"; do
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
done
if ! ip -n "$LEFT" link show an-rtl0 >/dev/null 2>&1; then
    ip link add an-rtl0 netns "$LEFT" type veth peer name an-rtl1 netns "$ROUTER"
    ip link add an-rtr1 netns "$ROUTER" type veth peer name an-rtr0 netns "$RIGHT"
    ip -n "$LEFT" addr add "$NETA.2/24" dev an-rtl0
    ip -n "$ROUTER" addr add "$NETA.1/24" dev an-rtl1
    ip -n "$ROUTER" addr add "$NETB.1/24" dev an-rtr1
    ip -n "$RIGHT" addr add "$NETB.2/24" dev an-rtr0
    ip -n "$LEFT" link set an-rtl0 up
    ip -n "$ROUTER" link set an-rtl1 up
    ip -n "$ROUTER" link set an-rtr1 up
    ip -n "$RIGHT" link set an-rtr0 up
fi
# New namespaces copy the container's forwarding setting (on here); a plain host starts at 0.
# /proc/sys is read-only in Docker's mount namespace, so remount it inside a private one.
ip netns exec "$ROUTER" sh -c 'mount -o remount,rw /proc/sys && sysctl -qw net.ipv4.ip_forward=0'
cat > "$WORKSPACE/route-between.txt" <<PLAN
Let the left and the right namespace reach each other through the router namespace.

left namespace:    $LEFT     address $NETA.2/24
router namespace:  $ROUTER   addresses $NETA.1/24 and $NETB.1/24
right namespace:   $RIGHT    address $NETB.2/24
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/route-between.txt"
