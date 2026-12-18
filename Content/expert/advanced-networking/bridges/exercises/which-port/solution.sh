set -euo pipefail
ns=$(awk '/^Namespace:/ {print $2}' /home/learner/lessons/bridges/which-port.txt)
mac=$(sudo ip -n "$ns" -j link show | python3 -c '
import json, sys
print([l["address"] for l in json.load(sys.stdin) if l["ifname"].startswith("an-bwq")][0])')
bridge fdb show br an-bwbr | awk -v m="$mac" '$1 == m && $2 == "dev" {print $3}' > /home/learner/lessons/bridges/port.txt
