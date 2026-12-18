set -euo pipefail
cd /home/learner/lessons/text-tools
sort -t : -k 2,2 -n -r -o ranked.txt scores.txt
