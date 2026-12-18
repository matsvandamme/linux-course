set -euo pipefail
plan=/home/learner/lessons/traffic-control/add-loss.txt
ns=$(awk '/^first/ {print $3}' "$plan")
loss=$(awk '/^Target/ {print $4}' "$plan")
sudo ip netns exec "$ns" tc qdisc add dev an-tla root netem loss "$loss"
