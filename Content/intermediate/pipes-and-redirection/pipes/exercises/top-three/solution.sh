set -euo pipefail
cd /home/learner/lessons/pipes
cut -d' ' -f1 access.log | sort | uniq -c | sort -rn | head -n 3 > top3.txt
