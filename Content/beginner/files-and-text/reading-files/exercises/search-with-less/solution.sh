set -euo pipefail
ws=/home/learner/lessons/reading-files
# The learner searches interactively in less; here we read the same line non-interactively.
code=$(awk '/door code for the server room/ { gsub(/[^0-9]/, "", $0); print; exit }' "$ws/handbook.txt")
[ -n "$code" ]
touch "$ws/code-$code"
