set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace traffic-control
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/add-delay.env
if [ ! -s "$env" ]; then
    words=(red blue green amber teal plum)
    i=$(( RANDOM % 6 ))
    printf 'NS1=an-td-%s-%d\nNS2=an-td-%s-%d\nNET=10.%d.%d\nDELAY=%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 3) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 100 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" "$(( 6 + RANDOM % 13 ))0" > "$env"
fi
. "$env"
for ns in "$NS1" "$NS2"; do
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
done
if ! ip -n "$NS1" link show an-tda >/dev/null 2>&1; then
    ip link add an-tda netns "$NS1" type veth peer name an-tdb netns "$NS2"
    ip -n "$NS1" addr add "$NET.1/24" dev an-tda
    ip -n "$NS2" addr add "$NET.2/24" dev an-tdb
    ip -n "$NS1" link set an-tda up
    ip -n "$NS2" link set an-tdb up
fi
cat > "$WORKSPACE/add-delay.txt" <<PLAN
first namespace:   $NS1   interface an-tda   address $NET.1
second namespace:  $NS2   interface an-tdb   address $NET.2

Target round-trip time: $DELAY ms

Make a ping from the first namespace to the second take about that long, by adding a delay with netem.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/add-delay.txt"
