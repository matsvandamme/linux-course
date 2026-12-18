set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/add-delay.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
for ns in "$NS1" "$NS2"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done

# Total netem delay (ms) configured on one interface, and the name of the qdisc kind found there.
qdisc_of() {  # namespace interface
    ip netns exec "$1" tc -j qdisc show dev "$2" 2>/dev/null | python3 -c '
import json, sys
try:
    qs = json.load(sys.stdin)
except Exception:
    qs = []
kinds = [q.get("kind", "?") for q in qs if q.get("root")]
delay = sum(q.get("options", {}).get("delay", {}).get("delay", 0) for q in qs if q.get("kind") == "netem")
print("%d %s" % (round(delay * 1000), kinds[0] if kinds else "none"))'
}
read -r d1 k1 <<< "$(qdisc_of "$NS1" an-tda)"
read -r d2 k2 <<< "$(qdisc_of "$NS2" an-tdb)"
total=$(( d1 + d2 ))
if [ "$total" -eq 0 ]; then
    if [ "$k1" != none ] && [ "$k1" != noqueue ] && [ "$k1" != netem ]; then fail "an-tda in $NS1 has a $k1 qdisc, which adds no delay. netem does."; fi
    fail "No netem delay is configured on either end of the cable yet."
fi
low=$(( DELAY * 9 / 10 )); high=$(( DELAY * 11 / 10 ))
if [ "$total" -lt "$low" ] || [ "$total" -gt "$high" ]; then
    fail "The configured delays add up to $total ms, but a ping should take about $DELAY ms. Remember that every packet crosses only the interfaces it's sent from: a request leaves one end and the reply leaves the other."
fi
avg=$(ip netns exec "$NS1" ping -c4 -i 0.2 -q -W3 "$NET.2" 2>/dev/null | awk -F/ '/^rtt/ {printf "%d", $5}')
[ -n "$avg" ] || fail "The ping from $NS1 to $NET.2 gets no answer."
if [ "$avg" -lt "$low" ]; then
    fail "netem is configured ($total ms), but a ping measures only $avg ms. Did the delay go on an interface that these packets don't leave through?"
fi
if [ "$avg" -gt $(( high + 25 )) ]; then
    fail "A ping takes $avg ms, more than the $DELAY ms you were asked for."
fi
pass "A ping now takes about $avg ms (asked for $DELAY): netem holds each outgoing packet back before it leaves the interface."
