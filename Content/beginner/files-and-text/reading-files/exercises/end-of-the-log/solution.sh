set -euo pipefail
ws=/home/learner/lessons/reading-files
code=$(tail -n 1 "$ws/backup.log" | awk '{ print $NF }')
[ -n "$code" ]
touch "$ws/$code"
