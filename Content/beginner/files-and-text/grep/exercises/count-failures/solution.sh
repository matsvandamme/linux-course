set -euo pipefail
ws=/home/learner/lessons/grep
# grep -c exits 1 when the count is 0, so don't let that stop the script.
n=$(grep -c 'Failed password' "$ws/auth.log" || true)
touch "$ws/failed-$n"
