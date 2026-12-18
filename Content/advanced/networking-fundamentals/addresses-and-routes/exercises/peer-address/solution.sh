set -euo pipefail
ping -c 1 -W 5 peer > /dev/null
getent ahostsv4 peer | awk '!d { print $1; d = 1 }' > /home/learner/lessons/addresses-and-routes/peer-ip
