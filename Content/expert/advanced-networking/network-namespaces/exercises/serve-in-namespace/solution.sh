set -euo pipefail
plan=/home/learner/lessons/network-namespaces/serve-in-namespace.txt
server=$(awk '/^server/ {print $3}' "$plan")
setsid sudo ip netns exec "$server" python3 -m http.server 8080 --directory /home/learner/lessons/network-namespaces/site </dev/null >/dev/null 2>&1 &
sleep 1
