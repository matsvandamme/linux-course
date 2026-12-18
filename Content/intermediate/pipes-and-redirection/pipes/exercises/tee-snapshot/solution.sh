set -euo pipefail
cd /home/learner/lessons/pipes
cut -d' ' -f1 access.log | sort -u | tee ips.txt | wc -l > ip-count.txt
