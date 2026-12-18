set -euo pipefail
ws=/home/learner/lessons/packet-capture
sudo timeout 30 tcpdump -p -n -i eth0 -c 3 -w "$ws/ssh.pcap" 'tcp port 22 and host peer' 2>/dev/null &
capture=$!
for attempt in 1 2 3 4 5 6 7 8 9 10; do
    sleep 1
    curl -s -o /dev/null http://peer/ || true      # traffic the filter must leave out
    nc -z -w 3 peer 22 2>/dev/null || true         # traffic it must keep
    [ -n "$(jobs -r)" ] || break   # stop once tcpdump has finished
done
wait "$capture"
