set -euo pipefail
ws=/home/learner/lessons/ownership
read -r owner group < <(stat -c '%U %G' "$ws/mystery.txt")
touch "$ws/answer/owner-$owner" "$ws/answer/group-$group"
