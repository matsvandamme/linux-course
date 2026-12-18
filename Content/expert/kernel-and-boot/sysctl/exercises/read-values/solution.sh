set -euo pipefail
ws=/home/learner/lessons/sysctl
xargs sysctl < "$ws/params.txt" > "$ws/values.txt"
