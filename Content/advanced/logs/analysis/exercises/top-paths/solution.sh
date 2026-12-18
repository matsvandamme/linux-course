set -euo pipefail
cd /home/learner/lessons/analysis
awk '{ print $7 }' access.log | sort | uniq -c | sort -rn | awk 'NR <= 3' > top-paths.txt
