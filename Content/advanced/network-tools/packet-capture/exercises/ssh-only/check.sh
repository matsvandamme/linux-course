set -uo pipefail
source /usr/local/lib/linuxcourse/checklib.sh
file=$LEARNER_HOME/lessons/packet-capture/ssh.pcap

[ -f "$file" ] || fail "There's no ssh.pcap in ~/lessons/packet-capture yet."
tcpdump -n -r "$file" >/dev/null 2>&1 \
    || fail "ssh.pcap isn't a capture file tcpdump can read. Save it with -w."
ssh_packets=$(tcpdump -n -r "$file" 'tcp port 22' 2>/dev/null | wc -l)
others=$(tcpdump -n -r "$file" 'not (tcp port 22)' 2>/dev/null | wc -l)
[ "$ssh_packets" -eq 0 ] && [ "$others" -eq 0 ] && fail "ssh.pcap has no packets. Make some SSH traffic (ssh peer true, or nc -z peer 22) while tcpdump is listening."
[ "$ssh_packets" -eq 0 ] && fail "ssh.pcap has no SSH packets, only other traffic. Filter on port 22 and connect to peer's SSH port during the capture."
[ "$others" -gt 0 ] && fail "ssh.pcap has $ssh_packets SSH packets but also $others others. Give tcpdump a capture filter, so that the kernel only hands it port 22."
pass "$ssh_packets packets, all on port 22: the filter ran in the kernel, so everything else never reached tcpdump."
