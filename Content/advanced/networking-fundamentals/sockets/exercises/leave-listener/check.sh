set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
record=/var/lib/linuxcourse/networking-fundamentals/sockets-tcp-port

[ -f "$record" ] || fail "The exercise isn't set up. Use Reset Lesson to draw a port."
port=$(cat "$record")

# Local addresses of the TCP listeners on that port (column 4 of ss -Hltn).
locals=$(ss -Hltn "sport = :$port" | awk '{ print $4 }')
if [ -z "$locals" ]; then
    [ -n "$(ss -Hlun "sport = :$port")" ] && fail "Something listens on UDP port $port, but the exercise asks for TCP. Leave out -u."
    fail "Nothing listens on TCP port $port. Start a listener with nc -l and keep it running, for example in the background with &."
fi
while read -r addr; do
    case $addr in
        0.0.0.0:"$port"|"[::]:$port"|"*:$port")
            pass "A TCP listener on $addr: the peer could connect to it. Stop it with kill %1 (or Reset Lesson) when you're done." ;;
    esac
done <<< "$locals"
case $(printf '%s\n' "$locals" | awk 'NR == 1') in
    127.*|"[::1]"*) fail "The listener on port $port is bound to loopback only, so the peer can't reach it. Leave out the address to listen on all of them." ;;
esac
fail "The listener on port $port is bound to $(printf '%s\n' "$locals" | awk 'NR == 1') only. Leave out the address to listen on all of them."
