set -euo pipefail
cd /home/learner/lessons/awk
awk -F, 'NR > 1 { total[$2] += $4 }
         END { for (u in total) printf "%-10s %8d\n", u, total[u] }' uploads.csv | sort > report.txt
