set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/add-loss.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
for ns in "$NS1" "$NS2"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done

# Probability (0..1) that a packet survives the netem on one interface, and the kind of its root qdisc.
survive_of() {  # namespace interface
    ip netns exec "$1" tc -j qdisc show dev "$2" 2>/dev/null | python3 -c '
import json, sys
try:
    qs = json.load(sys.stdin)
except Exception:
    qs = []
kinds = [q.get("kind", "?") for q in qs if q.get("root")]
keep = 1.0
for q in qs:
    if q.get("kind") == "netem":
        keep *= 1 - q.get("options", {}).get("loss-random", {}).get("loss", 0)
print("%.4f %s" % (keep, kinds[0] if kinds else "none"))'
}
read -r s1 k1 <<< "$(survive_of "$NS1" an-tla)"
read -r s2 k2 <<< "$(survive_of "$NS2" an-tlb)"
eff=$(awk -v a="$s1" -v b="$s2" 'BEGIN {printf "%.1f", (1 - a * b) * 100}')
if awk -v e="$eff" 'BEGIN {exit !(e == 0)}'; then
    if [ "$k1" != none ] && [ "$k1" != noqueue ] && [ "$k1" != netem ]; then fail "an-tla in $NS1 has a $k1 qdisc, which doesn't lose packets. netem does."; fi
    fail "No netem loss is configured on either end of the cable yet."
fi
if ! awk -v e="$eff" -v t="$LOSS" 'BEGIN {exit !(e >= t - 1.5 && e <= t + 1.5)}'; then
    fail "The configured loss comes to about $eff%, but the target is $LOSS%. A packet is lost if any interface it leaves through drops it."
fi
lost=$(ip netns exec "$NS1" ping -c 300 -i 0.01 -q -W1 "$NET.2" 2>/dev/null | awk '/packet loss/ {for (i = 1; i <= NF; i++) if ($i ~ /%$/) {sub(/%/, "", $i); printf "%d", $i}}')
[ -n "$lost" ] || fail "The ping from $NS1 to $NET.2 didn't finish."
if [ "$lost" -lt $(( LOSS / 3 )) ] || [ "$lost" -gt $(( LOSS * 2 )) ]; then
    fail "netem says about $eff%, but 300 pings lost $lost%. Does the loss sit on an interface these packets leave through?"
fi
pass "300 pings lost $lost% (asked for about $LOSS%): netem drops packets at random as they leave the interface."
