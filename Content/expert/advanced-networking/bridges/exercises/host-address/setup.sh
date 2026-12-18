set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace bridges
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/host-address.env
if [ ! -s "$env" ]; then
    words=(otter heron lynx badger falcon marten)
    i=$(( RANDOM % 6 ))
    printf 'NS1=an-bh-%s-%d\nNS2=an-bh-%s-%d\nNET=10.%d.%d\n' \
        "${words[$i]}" "$(( 100 + RANDOM % 900 ))" "${words[$(( (i + 3) % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 50 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" > "$env"
fi
. "$env"
if ! ip link show an-bhbr >/dev/null 2>&1; then
    ip link add an-bhbr type bridge
    ip link set an-bhbr up
fi
k=0
for ns in "$NS1" "$NS2"; do
    k=$(( k + 1 ))
    [ -e "/run/netns/$ns" ] || ip netns add "$ns"
    if ! ip -n "$ns" link show "an-bhq$k" >/dev/null 2>&1; then
        ip link add "an-bhp$k" type veth peer name "an-bhq$k"
        ip link set "an-bhq$k" netns "$ns"
        ip link set "an-bhp$k" master an-bhbr up
        ip -n "$ns" addr add "$NET.$k/24" dev "an-bhq$k"
        ip -n "$ns" link set "an-bhq$k" up
    fi
done
cat > "$WORKSPACE/host-address.txt" <<PLAN
The bridge an-bhbr connects the namespaces $NS1 ($NET.1) and $NS2 ($NET.2),
but the container itself isn't on their network yet.

Give the container the address $NET.254/24 on the bridge an-bhbr.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/host-address.txt"
