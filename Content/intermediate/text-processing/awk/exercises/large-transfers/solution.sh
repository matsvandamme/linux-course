set -euo pipefail
cd /home/learner/lessons/awk
awk '$5 > 50000 { print $3, $4 }' transfers.txt > large.txt
