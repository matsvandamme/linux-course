set -euo pipefail
plan=/home/learner/lessons/network-namespaces/loopback-up.txt
ns=$(awk '/^Namespace/ {print $2}' "$plan")
port=$(awk '/^Port/ {print $2}' "$plan")
sudo ip netns exec "$ns" ip link set lo up
sudo ip netns exec "$ns" curl -s -m 8 "http://127.0.0.1:$port/" > /home/learner/lessons/network-namespaces/token.txt
