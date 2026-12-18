set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/addresses-and-routes/peer-ip

want=$(getent ahostsv4 peer | awk '!d { print $1; d = 1 }')
[ -n "$want" ] || fail "The name peer doesn't resolve right now. Use Reset Lesson to restart the lab."

[ -f "$answer" ] || fail "There's no peer-ip file in ~/lessons/addresses-and-routes yet."
got=$(tr -d ' \t\r' < "$answer" | awk '!d && NF { print; d = 1 }')
[ -n "$got" ] || fail "peer-ip is empty. Ping the peer and write the address it answers from."
got=${got%/*}
[ "$got" = "$want" ] && pass "Right: the peer is $want, on the same link as you, which is why its replies keep ttl=64."
own=$(ip -4 -o addr show scope global | awk '{ split($4, a, "/"); print a[1] }')
printf '%s\n' "$own" | grep -xF -- "$got" > /dev/null && fail "$got is your own address. The peer's address is the one in ping's reply lines."
gw=$(ip -4 route show default | awk '!d { for (i = 1; i < NF; i++) if ($i == "via") { print $(i + 1); d = 1; break } }')
[ "$got" = "$gw" ] && fail "$got is the default gateway, not the peer. Ping peer and read the address it replies from."
fail "peer-ip says \"$got\", which isn't the peer's address. Run ping -c 1 peer and read the address in brackets."
