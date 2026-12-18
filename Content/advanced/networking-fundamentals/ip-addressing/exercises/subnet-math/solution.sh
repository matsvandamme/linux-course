set -euo pipefail
ws=/home/learner/lessons/ip-addressing
cidr=$(cat "$ws/cidr.txt")
ipcalc -n -b "$cidr" | awk '/^Network:/ { split($2, n, "/"); print n[1] }' > "$ws/network.txt"
ipcalc -n -b "$cidr" | awk '/^Hosts\/Net:/ { print $2 }' > "$ws/hosts.txt"
