set -euo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
make_workspace routing-and-nat
rec=/var/lib/linuxcourse/advanced-networking
install -d -m 700 /var/lib/linuxcourse "$rec"
env=$rec/masquerade-out.env
if [ ! -s "$env" ]; then
    words=(otter heron lynx badger falcon marten)
    printf 'NS=an-nt-%s-%d\nNET=10.%d.%d\n' "${words[$(( RANDOM % 6 ))]}" "$(( 100 + RANDOM % 900 ))" \
        "$(( 80 + RANDOM % 10 ))" "$(( 1 + RANDOM % 250 ))" > "$env"
fi
. "$env"
[ -e "/run/netns/$NS" ] || ip netns add "$NS"
if ! ip -n "$NS" link show an-ntn >/dev/null 2>&1; then
    ip link add an-ntr type veth peer name an-ntn netns "$NS"
    ip addr add "$NET.1/24" dev an-ntr
    ip link set an-ntr up
    ip -n "$NS" addr add "$NET.2/24" dev an-ntn
    ip -n "$NS" link set an-ntn up
    ip -n "$NS" link set lo up
fi
# The container has to be willing to forward. It is, because Docker's VM switched forwarding on.
if [ "$(cat /proc/sys/net/ipv4/ip_forward)" != 1 ]; then
    unshare --mount sh -c 'mount -o remount,rw /proc/sys && sysctl -qw net.ipv4.ip_forward=1'
fi
cat > "$WORKSPACE/masquerade-out.txt" <<PLAN
The namespace $NS (address $NET.2/24) hangs on the container's veth end an-ntr ($NET.1/24).

Let $NS fetch http://PEER/status from the peer's web server through the container,
which acts as its router. (The peer's address is what getent hosts peer prints.)
Use an nftables table of your own called an-nat, and don't touch Docker's.
PLAN
chown "$LEARNER:$LEARNER" "$WORKSPACE/masquerade-out.txt"
