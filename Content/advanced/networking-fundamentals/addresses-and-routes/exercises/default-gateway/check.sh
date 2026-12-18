set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/addresses-and-routes/gateway

want=$(ip -4 route show default | awk '!d { for (i = 1; i < NF; i++) if ($i == "via") { print $(i + 1); d = 1; break } }')
[ -n "$want" ] || fail "This container has no default gateway right now. Use Reset Lesson to restart the lab."

[ -f "$answer" ] || fail "There's no gateway file in ~/lessons/addresses-and-routes yet."
got=$(tr -d ' \t\r' < "$answer" | awk '!d && NF { print; d = 1 }')
[ -n "$got" ] || fail "gateway is empty. Write the default gateway's IP address into it."
[ "$got" = "$want" ] && pass "Right: anything without a more specific route goes via $want, the Docker bridge."
[ "${got%/*}" = "$want" ] && pass "Right: anything without a more specific route goes via $want, the Docker bridge."
own=$(ip -4 -o addr show scope global | awk '{ split($4, a, "/"); print a[1] }')
printf '%s\n' "$own" | grep -xF -- "${got%/*}" > /dev/null && fail "${got%/*} is this container's own address. The gateway is the address after via on the default line."
case $got in
    *.0/*|*/*) fail "\"$got\" looks like a network, not a router's address. The gateway follows the word via." ;;
esac
fail "gateway says \"$got\", which isn't the default gateway. Look at the line of ip route that starts with default."
