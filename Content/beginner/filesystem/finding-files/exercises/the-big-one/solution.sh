set -euo pipefail
ws=/home/learner/lessons/finding-files
find "$ws/archive" -type f -size +1M -exec cp {} "$ws/found/" \;
