set -euo pipefail
ws=/home/learner/lessons/packet-capture
sudo timeout 30 tcpdump -p -n -i eth0 -c 4 -w "$ws/http.pcap" 'tcp port 80 and host peer' 2>/dev/null &
capture=$!
# Make requests until tcpdump has its four packets (it may need a moment to start listening).
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    sleep 1
    curl -s -o /dev/null http://peer/status || true
    [ -n "$(jobs -r)" ] || break   # stop once tcpdump has finished
done
wait "$capture"
