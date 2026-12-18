set -euo pipefail
ws=/home/learner/lessons/grep
n=$(grep -c '^[[:upper:]][[:upper:]][[:upper:]]-[[:digit:]][[:digit:]][[:digit:]][[:digit:]]$' "$ws/codes.txt" || true)
touch "$ws/valid-$n"
