set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace traffic-control
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/add-loss.env
if [ ! -s "$env" ]; then
    words=(otter heron lynx badger falcon marten)
    i=$(( RANDOM % 6 ))
    printf 'NS1=an-tl-%s-%d\nNS2=an-tl-%s-%d\nNET=10.%d.%d\nLOSS=%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 3) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 110 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" "$(( 1 + RANDOM % 3 ))0" > "$env"
fi
. "$env"
for ns in "$NS1" "$NS2"; do
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
done
if ! ip -n "$NS1" link show an-tla >/dev/null 2>&1; then
    ip link add an-tla netns "$NS1" type veth peer name an-tlb netns "$NS2"
    ip -n "$NS1" addr add "$NET.1/24" dev an-tla
    ip -n "$NS2" addr add "$NET.2/24" dev an-tlb
    ip -n "$NS1" link set an-tla up
    ip -n "$NS2" link set an-tlb up
fi
cat > "$WORKSPACE/add-loss.txt" <<PLAN
first namespace:   $NS1   interface an-tla   address $NET.1
second namespace:  $NS2   interface an-tlb   address $NET.2

Target packet loss: $LOSS%

Make the link lose about that share of the packets you send between the two namespaces, with netem.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/add-loss.txt"
