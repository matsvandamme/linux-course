set -euo pipefail
ws=/home/learner/lessons/disk-usage
find "$ws/srv" -type f -size +1M > "$ws/big-files.txt"
