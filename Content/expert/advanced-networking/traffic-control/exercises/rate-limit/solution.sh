set -euo pipefail
plan=/home/learner/lessons/traffic-control/rate-limit.txt
server=$(awk '/^server/ {print $3}' "$plan")
rate=$(awk '/^Target/ {print $4}' "$plan")
sudo ip netns exec "$server" tc qdisc add dev an-trs root tbf rate "${rate}mbit" burst 32kb latency 400ms
