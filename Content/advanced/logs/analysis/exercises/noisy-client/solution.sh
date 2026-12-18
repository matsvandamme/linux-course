set -euo pipefail
cd /home/learner/lessons/analysis
awk '$9 ~ /^4/ { print $1 }' access.log | sort | uniq -c | sort -rn | awk 'NR == 1 { print $2 }' > noisy-client.txt
