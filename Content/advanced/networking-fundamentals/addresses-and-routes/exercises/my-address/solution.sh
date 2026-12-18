set -euo pipefail
ip -4 -o addr show dev eth0 | awk '!d { print $4; d = 1 }' > /home/learner/lessons/addresses-and-routes/my-address
