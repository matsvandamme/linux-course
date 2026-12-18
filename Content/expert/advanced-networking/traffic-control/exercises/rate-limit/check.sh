set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/rate-limit.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
for ns in "$SERVER" "$CLIENT"; do
    [ -e "/run/netns/$ns" ] || fail "The namespace $ns is gone. Use Reset Lesson to recreate it."
done
want=$(( RATE * 125000 ))   # bytes per second

# "<kind> <rate in bytes/s>" of the root qdisc of an interface.
root_of() {  # namespace interface
    ip netns exec "$1" tc -j qdisc show dev "$2" 2>/dev/null | python3 -c '
import json, sys
try:
    qs = json.load(sys.stdin)
except Exception:
    qs = []
for q in qs:
    if q.get("root"):
        print(q.get("kind", "?"), q.get("options", {}).get("rate", 0)); sys.exit(0)
print("none 0")'
}
read -r kind rate <<< "$(root_of "$SERVER" an-trs)"
if [ "$kind" != tbf ]; then
    read -r ckind _ <<< "$(root_of "$CLIENT" an-trc)"
    if [ "$ckind" = tbf ]; then
        fail "There's a tbf on the client's interface, but the download flows the other way: a qdisc only shapes what leaves its own interface. Shape the interface the data leaves through."
    fi
    fail "The server's interface an-trs has no tbf qdisc yet (it has: $kind)."
fi
if [ "$rate" -lt $(( want * 85 / 100 )) ] || [ "$rate" -gt $(( want * 115 / 100 )) ]; then
    fail "The tbf is set to $(( rate * 8 / 1000000 )) mbit/s (that's $rate bytes/s), but the target is $RATE mbit/s."
fi
speed=$(ip netns exec "$CLIENT" curl -s -m 20 -o /dev/null -w '%{speed_download}' "http://$NET.1:8000/big.bin" 2>/dev/null)
speed=${speed%%.*}
[ -n "$speed" ] && [ "$speed" -gt 0 ] || fail "The download from http://$NET.1:8000/big.bin fails or crawls. Is burst big enough? A tbf whose bucket is smaller than rate/HZ drops packets."
if [ "$speed" -gt $(( want * 125 / 100 )) ]; then
    fail "tbf is configured, but the download ran at $(( speed * 8 / 1000000 )) mbit/s, well above $RATE. Is it on the interface the data leaves through?"
fi
if [ "$speed" -lt $(( want * 55 / 100 )) ]; then
    fail "The download only reached $(( speed * 8 / 1000000 )) mbit/s, far below $RATE. A burst that is too small starves the bucket: try a few tens of kilobytes."
fi
pass "The download ran at about $(( speed * 8 / 1000000 )) mbit/s (target $RATE): tbf lets packets out only as fast as its bucket fills."
