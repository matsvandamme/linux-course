set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/addresses-and-routes/my-address

# The interface that carries the default route, and its IPv4 address with prefix.
dev=$(ip -4 route show default | awk '!d { for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); d = 1; break } }')
[ -n "$dev" ] || fail "This container has no default route right now. Use Reset Lesson to restart the lab."
want=$(ip -4 -o addr show dev "$dev" scope global | awk '!d { print $4; d = 1 }')
[ -n "$want" ] || fail "$dev has no IPv4 address right now. Use Reset Lesson to restart the lab."

[ -f "$answer" ] || fail "There's no my-address file in ~/lessons/addresses-and-routes yet."
got=$(tr -d ' \t\r' < "$answer" | awk '!d && NF { print; d = 1 }')
[ -n "$got" ] || fail "my-address is empty. Write $dev's IPv4 address with its prefix, like 10.1.2.3/24."
[ "$got" = "$want" ] && pass "Right: $dev has $want. The /${want#*/} says how much of it names the network."
[ "$got" = "${want%/*}" ] && fail "That's the address, but without its prefix length. Add the /NN that ip addr shows after it."
case $got in
    127.*) fail "$got is the loopback address on lo. Look at $dev instead." ;;
esac
fail "my-address says \"$got\", but that isn't $dev's IPv4 address and prefix. Look for the inet line in ip addr show dev $dev."
