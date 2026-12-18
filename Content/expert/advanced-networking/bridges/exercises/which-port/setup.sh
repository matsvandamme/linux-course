set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace bridges
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/which-port.env
if [ ! -s "$env" ]; then
    words=(cedar birch alder maple willow rowan)
    i=$(( RANDOM % 6 ))
    printf 'NS1=an-bw-%s-%d\nNS2=an-bw-%s-%d\nNS3=an-bw-%s-%d\nNET=10.%d.%d\nTARGET=%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 2) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "${words[$(( (i + 4) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 60 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" "$(( 1 + RANDOM % 3 ))" > "$env"
fi
. "$env"
if ! ip link show an-bwbr >/dev/null 2>&1; then
    ip link add an-bwbr type bridge
    ip link set an-bwbr up
fi
for k in 1 2 3; do
    eval "ns=\$NS$k"
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
    if ! ip -n "$ns" link show "an-bwq$k" >/dev/null 2>&1; then
        ip link add "an-bwp$k" type veth peer name "an-bwq$k"
        ip link set "an-bwq$k" netns "$ns"
        ip link set "an-bwp$k" master an-bwbr up
        ip -n "$ns" addr add "$NET.$k/24" dev "an-bwq$k"
        ip -n "$ns" link set "an-bwq$k" up
    fi
done
# Traffic from every namespace, so that the bridge has seen all three MAC addresses.
sleep 1
ip netns exec "$NS1" ping -c1 -W2 "$NET.2" >/dev/null 2>&1 || true
ip netns exec "$NS2" ping -c1 -W2 "$NET.3" >/dev/null 2>&1 || true
ip netns exec "$NS3" ping -c1 -W2 "$NET.1" >/dev/null 2>&1 || true
eval "target=\$NS$TARGET"
cat > "$WORKSPACE/which-port.txt" <<PLAN
The bridge an-bwbr connects three namespaces: $NS1, $NS2 and $NS3.

Which port of the bridge (which interface in the container) leads to the namespace below?
Namespace: $target

Write the port's name to ~/lessons/bridges/port.txt.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/which-port.txt"
rm -f "$WORKSPACE/port.txt"
