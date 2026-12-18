set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
answer=$LEARNER_HOME/lessons/sockets/udp-port
record=/var/lib/linuxcourse/networking-fundamentals/sockets-udp-port

[ -f "$record" ] || fail "The mystery service isn't set up. Use Reset Lesson to start it."
want=$(cat "$record")
[ -n "$(ss -Hlun "sport = :$want")" ] || fail "The mystery service has stopped. Use Reset Lesson to start it again."

[ -f "$answer" ] || fail "There's no udp-port file in ~/lessons/sockets yet."
got=$(tr -d ' \t\r' < "$answer" | awk '!d && NF { print; d = 1 }')
got=${got##*:}
[ -n "$got" ] || fail "udp-port is empty. Write the port number socat listens on."
[ "$got" = "$want" ] && pass "Right: socat listens on UDP port $want on every address. Only sudo ss -p could name its owner, because it's root's."
if ss -Hlun src 127.0.0.11 | awk -v p="$got" '{ for (i = 1; i <= NF; i++) if ($i ~ ":" p "$") f = 1 } END { exit !f }'; then
    fail "Port $got belongs to the socket on 127.0.0.11: that's Docker's DNS server. Look for the one owned by socat."
fi
[ -n "$(ss -Hltn "sport = :$got")" ] && fail "Port $got is a TCP listener. The question asks about UDP: use -u."
fail "Nothing called socat listens on UDP port $got. Run ss with -u, -l, -n and -p, as root."
