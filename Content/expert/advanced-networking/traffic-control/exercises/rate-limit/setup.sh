set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace traffic-control
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/rate-limit.env
if [ ! -s "$env" ]; then
    words=(cedar birch alder maple willow rowan)
    i=$(( RANDOM % 6 ))
    rates=(4 5 6 8)
    printf 'SERVER=an-tr-%s-%d\nCLIENT=an-tr-%s-%d\nNET=10.%d.%d\nRATE=%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 3) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 120 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" "${rates[$(( RANDOM % 4 ))]}" > "$env"
fi
. "$env"
for ns in "$SERVER" "$CLIENT"; do
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
done
if ! ip -n "$SERVER" link show an-trs >/dev/null 2>&1; then
    ip link add an-trs netns "$SERVER" type veth peer name an-trc netns "$CLIENT"
    ip -n "$SERVER" addr add "$NET.1/24" dev an-trs
    ip -n "$CLIENT" addr add "$NET.2/24" dev an-trc
    ip -n "$SERVER" link set an-trs up
    ip -n "$CLIENT" link set an-trc up
fi
docroot=/tmp/an-tr-site-$SERVER
if [ ! -f "$docroot/big.bin" ]; then
    install -d "$docroot"
    head -c 1500000 /dev/zero > "$docroot/big.bin"
fi
if ! ip netns exec "$SERVER" ss -Hltn 2>/dev/null | awk '$4 ~ /:8000$/ {f=1} END {exit !f}'; then
    ip netns exec "$SERVER" setsid python3 -m http.server 8000 --directory "$docroot" </dev/null >/dev/null 2>&1 &
    sleep 1
fi
cat > "$WORKSPACE/rate-limit.txt" <<PLAN
server namespace:  $SERVER   interface an-trs   address $NET.1   (serves big.bin, 1.5 MB, on port 8000)
client namespace:  $CLIENT   interface an-trc   address $NET.2

Target download speed: $RATE mbit/s

Limit the speed at which the client can download http://$NET.1:8000/big.bin, with a token bucket filter (tbf).
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/rate-limit.txt"
