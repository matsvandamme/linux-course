set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/three-on-a-bridge.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
for ns in "$NS1" "$NS2" "$NS3"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done

# For each namespace: which interface holds its address, and is that interface's peer a port of a bridge?
root_links=$(ip -d -j link show)
verdict=$(
    for k in 1 2 3; do
        eval "ns=\$NS$k"
        ip -n "$ns" -d -j addr show 2>/dev/null | NS="$ns" ADDR="$NET.$k/24" ROOT="$root_links" python3 -c '
import json, os, sys
ns, want = os.environ["NS"], os.environ["ADDR"]
root = {l["ifindex"]: l for l in json.loads(os.environ["ROOT"])}
for link in json.load(sys.stdin):
    for a in link.get("addr_info", []):
        if a.get("family") == "inet" and "%s/%d" % (a["local"], a["prefixlen"]) == want:
            if "UP" not in link.get("flags", []):
                print("ERR %s: %s has its address but is still DOWN." % (ns, link["ifname"])); sys.exit(0)
            peer = root.get(link.get("link_index"))
            if peer is None or peer.get("linkinfo", {}).get("info_kind") != "veth":
                print("ERR %s: %s isn'"'"'t one end of a veth pair whose other end is in the container." % (ns, link["ifname"])); sys.exit(0)
            master = peer.get("master")
            if not master:
                print("ERR %s: the container-side end %s of its veth pair isn'"'"'t plugged into a bridge." % (ns, peer["ifname"])); sys.exit(0)
            kind = next((l.get("linkinfo", {}).get("info_kind") for l in root.values() if l["ifname"] == master), None)
            if kind != "bridge":
                print("ERR %s: %s is enslaved to %s, which isn'"'"'t a bridge." % (ns, peer["ifname"], master)); sys.exit(0)
            print("OK " + master); sys.exit(0)
print("ERR %s doesn'"'"'t have the address %s yet." % (ns, want))'
    done
)
err=$(printf '%s\n' "$verdict" | awk '/^ERR / {sub(/^ERR /, ""); print; exit}')
[ -z "$err" ] || fail "$err"
bridges=$(printf '%s\n' "$verdict" | awk '/^OK / {print $2}' | sort -u)
[ "$(printf '%s\n' "$bridges" | wc -l)" = 1 ] || fail "The three namespaces hang off different bridges. They need to share one."
for pair in "$NS1 $NET.2" "$NS1 $NET.3" "$NS2 $NET.1" "$NS2 $NET.3" "$NS3 $NET.1" "$NS3 $NET.2"; do
    set -- $pair
    ip netns exec "$1" ping -c1 -W3 "$2" >/dev/null 2>&1 || fail "A ping from $1 to $2 gets no answer. Is the bridge up?"
done
pass "All three namespaces reach each other through bridge $bridges. One bridge replaces three cables."
