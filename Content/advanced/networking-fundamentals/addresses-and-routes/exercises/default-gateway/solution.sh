set -euo pipefail
ip route show default | awk '!d && $1 == "default" { print $3; d = 1 }' > /home/learner/lessons/addresses-and-routes/gateway
