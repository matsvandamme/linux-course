set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/host-address.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
ip link show an-bhbr >/dev/null 2>&1 || fail "The bridge an-bhbr is gone. Use Reset Lesson to recreate it."
for ns in "$NS1" "$NS2"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done
if ! ip -4 -o addr show dev an-bhbr 2>/dev/null | grep -F " $NET.254/24 " >/dev/null; then
    on_other=$(ip -4 -o addr show 2>/dev/null | awk -v a="$NET.254/24" '$4 == a {print $2}')
    [ -n "$on_other" ] && fail "$NET.254/24 is on $on_other, not on the bridge an-bhbr."
    fail "The bridge an-bhbr doesn't have the address $NET.254/24 yet."
fi
ip -o link show dev an-bhbr 2>/dev/null | grep -F "UP" >/dev/null || fail "The bridge an-bhbr is down."
for target in "$NET.1" "$NET.2"; do
    ping -c1 -W3 "$target" >/dev/null 2>&1 || fail "The container's ping to $target gets no answer."
done
ip netns exec "$NS1" ping -c1 -W3 "$NET.254" >/dev/null 2>&1 || fail "$NS1 can't ping back to $NET.254."
pass "The container is now a host on the bridged network: it reaches both namespaces, and they reach it."
