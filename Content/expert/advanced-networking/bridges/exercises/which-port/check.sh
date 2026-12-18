set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
rec=/var/lib/linuxcourse/advanced-networking/which-port.env
[ -f "$rec" ] || fail "The exercise isn't set up. Use Reset Lesson to prepare it."
. "$rec"
ip link show an-bwbr >/dev/null 2>&1 || fail "The bridge an-bwbr is gone. Use Reset Lesson to recreate it."
file=$LEARNER_HOME/lessons/bridges/port.txt
[ -s "$file" ] || fail "~/lessons/bridges/port.txt doesn't exist yet."
got=$(tr -d '[:space:]' < "$file")
want=an-bwp$TARGET
if [ "$got" = "$want" ]; then
    pass "Yes: $want. The bridge learned that MAC address on that port, which is how it knows where to send frames for it."
fi
case $got in
    an-bwp[123]) fail "$got is a port of the bridge, but it leads to a different namespace. Match the MAC address of the namespace's interface against the forwarding table." ;;
    an-bwq*) fail "$got is the end inside a namespace. You want the bridge port, the interface in the container." ;;
esac
fail "$got isn't a port of the bridge an-bwbr. Look for the port name after dev in the forwarding table."
