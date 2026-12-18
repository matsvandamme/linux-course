set -euo pipefail
ws=/home/learner/lessons/packet-capture
# The SYN's source is shown as address.port, for example 172.19.0.3.59678.
source=$(tcpdump -n -r "$ws/http.pcap" 'tcp[tcpflags] & (tcp-syn|tcp-ack) == tcp-syn' 2>/dev/null | awk 'NR == 1 { print $3 }')
echo "${source##*.}" > "$ws/client-port.txt"
