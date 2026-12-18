set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/masquerade-out.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
[ -e "/run/netns/$NS" ] || fail "The namespace $NS is gone. Use Reset Lesson to recreate it."
nft list table ip nat >/dev/null 2>&1 || fail "Docker's table ip nat is gone, probably through nft flush ruleset: the name peer can't be resolved now. Use Reset Lesson."
peer=$(getent hosts peer | awk '{print $1; exit}')
[ -n "$peer" ] || fail "The name peer doesn't resolve. Use Reset Lesson."
[ "$(cat /proc/sys/net/ipv4/ip_forward)" = 1 ] || fail "The container's own net.ipv4.ip_forward is off, so it won't route for $NS."
[ -n "$(ip -n "$NS" route show default 2>/dev/null)" ] || fail "$NS has no default route, so it doesn't know where to send packets for the peer."

has_rule=$(nft -j list table ip an-nat 2>/dev/null | python3 -c '
import json, sys
try:
    items = json.load(sys.stdin)["nftables"]
except Exception:
    print("no-table"); sys.exit(0)
nat_chains = {i["chain"]["name"] for i in items
              if "chain" in i and i["chain"].get("type") == "nat" and i["chain"].get("hook") == "postrouting"}
if not nat_chains:
    print("no-chain"); sys.exit(0)
for i in items:
    r = i.get("rule")
    if r and r["chain"] in nat_chains and any("masquerade" in e or "snat" in e for e in r["expr"]):
        print("ok"); sys.exit(0)
print("no-rule")')
case $has_rule in
    no-table) fail "There's no nftables table ip an-nat yet, so nothing rewrites the namespace's source address." ;;
    no-chain) fail "ip an-nat has no chain of type nat on the postrouting hook." ;;
    no-rule)  fail "The postrouting nat chain in an-nat has no masquerade (or snat) rule yet." ;;
esac
got=$(ip netns exec "$NS" curl -s -m 8 "http://$peer/status" 2>/dev/null)
case $got in
    *"peer is up"*) pass "$NS fetched the peer's status page. The peer saw the container's address, not $NET.2: that's masquerade at work." ;;
esac
fail "The table and rule exist, but $NS still can't fetch http://$peer/status. Does the rule match the namespace's source network and the outgoing interface eth0?"
