set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/connect-two.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"

for ns in "$NS1" "$NS2"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done

# Prints "<interface> <link kind> <UP|DOWN>" for the interface of namespace $1 that holds address $2.
holder() {
    ip -n "$1" -d -j addr show 2>/dev/null | python3 -c '
import json, sys
want = sys.argv[1]
for link in json.load(sys.stdin):
    for a in link.get("addr_info", []):
        if a.get("family") == "inet" and "%s/%d" % (a["local"], a["prefixlen"]) == want:
            kind = link.get("linkinfo", {}).get("info_kind", "none")
            print(link["ifname"], kind, "UP" if "UP" in link.get("flags", []) else "DOWN")
            sys.exit(0)
sys.exit(1)' "$2"
}

a=$(holder "$NS1" "$NET.1/24") || fail "$NS1 doesn't have the address $NET.1/24 on any interface yet."
b=$(holder "$NS2" "$NET.2/24") || fail "$NS2 doesn't have the address $NET.2/24 on any interface yet."
set -- $a; a_if=$1 a_kind=$2 a_state=$3
set -- $b; b_if=$1 b_kind=$2 b_state=$3
[ "$a_kind" = veth ] || fail "In $NS1 the address sits on $a_if, which is a $a_kind device, not one end of a veth pair."
[ "$b_kind" = veth ] || fail "In $NS2 the address sits on $b_if, which is a $b_kind device, not one end of a veth pair."
[ "$a_state" = UP ] || fail "$a_if in $NS1 has its address but is still DOWN: switch it on with ip link set."
[ "$b_state" = UP ] || fail "$b_if in $NS2 has its address but is still DOWN: switch it on with ip link set."
if ip -n "$NS1" -4 addr show 2>/dev/null | grep -F "$NET.2/" >/dev/null; then
    fail "$NS1 also holds $NET.2, so a ping to it never leaves the namespace. Give each address to its own namespace."
fi
if ip netns exec "$NS1" ping -c1 -W3 "$NET.2" >/dev/null 2>&1 && ip netns exec "$NS2" ping -c1 -W3 "$NET.1" >/dev/null 2>&1; then
    pass "$NS1 and $NS2 reach each other over a veth pair. They're separate network stacks, joined by one virtual cable."
fi
fail "The addresses are in place but a ping between $NS1 and $NS2 gets no answer. Are both ends of the same veth pair, and is each end up?"
