set -euo pipefail
ws=/home/learner/lessons/overview
findmnt -n -o TARGET -T "$(cat "$ws/question.txt")" > "$ws/mountpoint.txt"
