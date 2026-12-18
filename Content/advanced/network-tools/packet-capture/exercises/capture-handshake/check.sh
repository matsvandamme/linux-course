set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/packet-capture/http.pcap

[ -f "$file" ] || fail "There's no http.pcap in ~/lessons/packet-capture yet."
[ -s "$file" ] || fail "http.pcap is empty. tcpdump writes the file when it stops: let -c finish, or press Control-C."
tcpdump -n -r "$file" >/dev/null 2>&1 \
    || fail "http.pcap isn't a capture file tcpdump can read. Save with -w, not by redirecting tcpdump's text output with >."
syns=$(tcpdump -n -r "$file" 'tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn and tcp dst port 80' 2>/dev/null | wc -l)
[ "$syns" -ge 1 ] && pass "http.pcap holds the opening SYN to port 80: the first step of the three-way handshake."
total=$(tcpdump -n -r "$file" 2>/dev/null | wc -l)
[ "$total" -eq 0 ] && fail "http.pcap has no packets. Start the capture first, then run curl while it's listening."
fail "http.pcap has $total packets, but no SYN to port 80. Start tcpdump before you run curl, so that it sees the connection open."
