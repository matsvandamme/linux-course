set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
ws=$LEARNER_HOME/lessons/packet-capture
file=$ws/client-port.txt

[ -f "$ws/http.pcap" ] || fail "There's no http.pcap yet. Do the capture exercise first."
[ -f "$file" ] || fail "There's no client-port.txt in ~/lessons/packet-capture yet."
answer=$(tr -d '[:space:]' < "$file")
[[ $answer =~ ^[0-9]+$ ]] || fail "client-port.txt should contain only a port number."
ports=$(tcpdump -n -r "$ws/http.pcap" 'tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn and tcp dst port 80' 2>/dev/null \
    | awk '{ n = split($3, part, "."); print part[n] }')
[ -n "$ports" ] || fail "http.pcap has no SYN to port 80 to read a port from. Capture again."
printf '%s\n' "$ports" | grep -x -- "$answer" >/dev/null \
    && pass "Port $answer: the kernel picked it from the ephemeral range for this one connection. The server always uses 80."
[ "$answer" = 80 ] && fail "80 is the server's port. You want the port on your side of the connection, in the SYN's source."
fail "$answer isn't the source port of a SYN in http.pcap. Read the first packet's source: address, then a dot, then the port."
