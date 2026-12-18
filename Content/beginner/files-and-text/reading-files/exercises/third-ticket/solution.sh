set -euo pipefail
ws=/home/learner/lessons/reading-files
id=$(head -n 3 "$ws/tickets.txt" | tail -n 1 | awk '{ print $1 }')
[ -n "$id" ]
touch "$ws/$id"
