set -euo pipefail
plan=/home/learner/lessons/traffic-control/add-delay.txt
ns=$(awk '/^first/ {print $3}' "$plan")
delay=$(awk '/^Target/ {print $4}' "$plan")
sudo ip netns exec "$ns" tc qdisc add dev an-tda root netem delay "${delay}ms"
