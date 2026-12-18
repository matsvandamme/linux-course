set -euo pipefail
addr=$(awk '/^Give the container/ {print $6}' /home/learner/lessons/bridges/host-address.txt)
sudo ip addr add "$addr" dev an-bhbr
