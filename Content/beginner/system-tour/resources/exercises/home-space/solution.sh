set -euo pipefail
df -h --output=avail /home/learner | awk 'NR == 2 { print $1 }' > /home/learner/lessons/resources/home-avail.txt
